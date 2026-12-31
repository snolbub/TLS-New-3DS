# Generic single-framebuffer Windows display compatibility for RGSS.
# v9: virtual desktop windows plus a separate profile/input/timing adapter.
# These are logical handles only; they do not create actual native windows.
module ThreeDSDisplayCompat
  @windows = {}
  @next_handle = 10

  def self.log(message)
    $stderr.puts("[3DS display compatibility v9] #{message}")
    $stderr.flush
  rescue StandardError
    nil
  end

  def self.dimensions
    w, h = Graphics.width.to_i, Graphics.height.to_i
    [w > 0 ? w : 544, h > 0 ? h : 416]
  rescue StandardError
    [544, 416]
  end

  def self.int(value)
    value.respond_to?(:to_i) ? value.to_i : 0
  end

  def self.signed(value)
    n = int(value) & 0xffffffff
    n >= 0x80000000 ? n - 0x100000000 : n
  end

  def self.write_words(buffer, values, offset = 0)
    return 0 unless buffer.is_a?(String) && buffer.bytesize >= offset + values.size * 4
    buffer[offset, values.size * 4] = values.map { |v| int(v) & 0xffffffff }.pack("V*")
    1
  end

  def self.window(handle)
    @windows[int(handle)]
  end

  def self.create_window(args, extended)
    a = extended ? args : [0] + args
    width, height = dimensions
    x, y = signed(a[4]), signed(a[5])
    w, h = signed(a[6]), signed(a[7])
    x = 0 if x == -2147483648
    y = 0 if y == -2147483648
    w = width if w < 0
    h = height if h < 0
    handle = @next_handle
    @next_handle += 1
    @windows[handle] = {
      :x => x, :y => y, :w => w, :h => h,
      :parent => int(a[8]), :visible => (int(a[3]) & 0x10000000) != 0,
      :longs => {-16 => int(a[3]), -20 => int(a[0])}
    }
    log("Created virtual auxiliary window #{handle}")
    handle
  end

  def self.destroy_window(handle)
    @windows.delete(int(handle)) ? 1 : 0
  end

  def self.position(handle, x, y, w, h, flags = 0)
    entry = window(handle)
    if entry
      if (int(flags) & 2) == 0
        entry[:x], entry[:y] = signed(x), signed(y)
      end
      if (int(flags) & 1) == 0
        entry[:w], entry[:h] = [signed(w), 0].max, [signed(h), 0].max
      end
      entry[:visible] = true if (int(flags) & 0x40) != 0
      entry[:visible] = false if (int(flags) & 0x80) != 0
    end
    1
  end

  def self.rect(handle, client = false)
    w, h = dimensions
    entry = window(handle)
    return [0, 0, w, h] unless entry
    x, y = client ? [0, 0] : [entry[:x], entry[:y]]
    [x, y, x + entry[:w], y + entry[:h]]
  end

  class DisplayAPI
    def initialize(dll, function, *_signature)
      @dll = dll.to_s.downcase.sub(/\.dll\z/, "")
      @function = function.to_s
      ThreeDSWin32Extras.api("Declared", @dll, @function)
    end

    def call(*args)
      function = @function.sub(/[AW]\z/, "")
      ThreeDSLegacyDL.with_buffers(@dll, function, args) do |converted|
        dispatch(*converted)
      end
    end

    def dispatch(*args)
      c = ThreeDSDisplayCompat
      w, h = c.dimensions
      func = @function.sub(/[AW]\z/, "")

      if @dll == "user32"
        case func
        when "CreateWindowEx" then c.create_window(args, true)
        when "CreateWindow" then c.create_window(args, false)
        when "DestroyWindow" then c.destroy_window(args[0])
        when "GetDesktopWindow", "GetForegroundWindow", "GetActiveWindow",
             "GetFocus", "FindWindow", "FindWindowEx",
             "GetDC", "GetWindowDC", "MonitorFromWindow", "MonitorFromPoint",
             "MonitorFromRect"
          1
        when "GetSystemMetrics"
          case c.int(args[0])
          when 0, 16, 61, 78 then w
          when 1, 17, 62, 79 then h
          when 80 then 1
          else 0
          end
        when "GetWindowRect", "GetClientRect"
          c.write_words(args[1], c.rect(args[0], func == "GetClientRect"))
        when "GetMonitorInfo"
          c.write_words(args[1], [0, 0, w, h, 0, 0, w, h, 1], 4)
        when "SystemParametersInfo"
          if c.int(args[0]) == 0x30
            c.write_words(args[2], [0, 0, w, h])
          else
            0
          end
        when "GetWindowLong", "GetWindowLongPtr", "GetClassLong", "GetClassLongPtr"
          entry = c.window(args[0])
          index = c.signed(args[1])
          entry ? entry[:longs].fetch(index, 0) : (index == -16 ? 0x10CF0000 : 0)
        when "SetWindowLong", "SetWindowLongPtr", "SetClassLong", "SetClassLongPtr"
          entry = c.window(args[0])
          index = c.signed(args[1])
          old = entry ? entry[:longs].fetch(index, 0) : (index == -16 ? 0x10CF0000 : 1)
          entry[:longs][index] = c.int(args[2]) if entry
          old
        when "SetWindowPos"
          c.position(args[0], args[2], args[3], args[4], args[5], args[6])
        when "MoveWindow"
          c.position(args[0], args[1], args[2], args[3], args[4])
        when "ShowWindow"
          entry = c.window(args[0])
          old = entry ? (entry[:visible] ? 1 : 0) : 1
          entry[:visible] = c.int(args[1]) != 0 if entry
          old
        when "SetParent"
          entry = c.window(args[0])
          old = entry ? entry[:parent] : 0
          entry[:parent] = c.int(args[1]) if entry
          old
        when "GetParent"
          entry = c.window(args[0])
          entry ? entry[:parent] : 0
        when "GetWindow", "GetMenu", "GetTopWindow"
          0
        when "RegisterClass", "RegisterClassEx" then 1
        when "UnregisterClass", "UpdateWindow", "SetForegroundWindow",
             "SetActiveWindow", "SetFocus", "ReleaseDC", "SetCursorPos",
             "AdjustWindowRect", "AdjustWindowRectEx", "ClientToScreen",
             "ScreenToClient", "SetWindowText", "SetLayeredWindowAttributes",
             "UpdateLayeredWindow", "SetWindowRgn", "RedrawWindow", "InvalidateRect",
             "ValidateRect", "BringWindowToTop", "DrawMenuBar", "SetMenu",
             "EnableWindow", "LockWindowUpdate"
          1
        when "IsWindow"
          c.int(args[0]) == 1 || c.window(args[0]) ? 1 : 0
        when "IsWindowVisible"
          entry = c.window(args[0])
          entry ? (entry[:visible] ? 1 : 0) : (c.int(args[0]) == 1 ? 1 : 0)
        when "FillRect"
          # Desktop-only auxiliary windows are virtual on the 3DS.
          1
        when "SendInput"
          ThreeDSWin32Input.send_input(args[0], args[1], args[2])
        when "GetKeyboardLayout"
          ThreeDSWin32Input.layout
        when "MapVirtualKeyEx", "MapVirtualKey"
          ThreeDSWin32Input.map_virtual_key(args[0], args[1])
        when "ToUnicodeEx", "ToUnicode"
          ThreeDSWin32Input.to_unicode(args)
        when "GetAsyncKeyState", "GetKeyState"
          ThreeDSWin32Input.key_down?(args[0]) ? -32768 : 0
        when "GetKeyboardState"
          ThreeDSWin32Input.keyboard(args[0])
        when "IsIconic", "IsZoomed"
          0
        when "GetCursorPos"
          c.write_words(args[0], [0, 0])
        when "ShowCursor"
          0
        when "GetDpiForWindow", "GetDpiForSystem"
          96
        when "GetWindowPlacement"
          c.write_words(args[1], [0, 1, 0, 0, 0, 0] + c.rect(args[0]), 4)
        when "SetWindowPlacement"
          1
        when "GetWindowThreadProcessId"
          c.write_words(args[1], [1])
          1
        else
          unsupported
        end
      elsif @dll == "gdi32"
        case func
        when "GetDeviceCaps"
          case c.int(args[1])
          when 8, 118 then w
          when 10, 117 then h
          when 12 then 32
          when 14 then 1
          when 88, 90 then 96
          else 0
          end
        when "GetStockObject", "CreateSolidBrush", "CreateCompatibleDC",
             "CreateCompatibleBitmap", "CreateRectRgn", "CreateRectRgnIndirect",
             "SelectObject", "DeleteDC", "DeleteObject", "BitBlt", "PatBlt",
             "StretchBlt", "SetBkColor", "SetTextColor"
          1
        else
          unsupported
        end
      elsif ["xinput1_3", "xinput9_1_0", "xinput1_4", "xinput1_2", "xinput1_1"].include?(@dll)
        case func
        when "XInputGetState"
          ThreeDSWin32Input.xinput_get(args[0], args[1])
        when "XInputSetState"
          ThreeDSWin32Input.xinput_set(args[0], args[1])
        else
          unsupported
        end
      elsif ["steam_api", "steam_api64"].include?(@dll) && func == "SteamAPI_Init"
        # There is no Steam client on the 3DS. Report a real initialization
        # failure so the supplied game's existing unavailable/offline branch
        # remains in effect. Do not simulate a successful Steam session, any
        # license or DLC status, or other Steam service calls.
        unless @steam_unavailable_reported
          ThreeDSWin32Extras.report("Steam initialization unavailable; original offline/failure path retained.")
          @steam_unavailable_reported = true
        end
        0
      elsif @dll == "kernel32"
        x = ThreeDSWin32Extras
        if ThreeDSWin32Extras::PROFILE_FUNCS.include?(func)
          x.profile(func, @function, args)
        else
          case func
          when "GetTickCount" then (x.microseconds / 1000) & 0xffffffff
          when "GetTickCount64" then x.microseconds / 1000
          when "QueryPerformanceCounter"
            x.write_binary(args[0], [x.microseconds].pack("Q<"))
          when "QueryPerformanceFrequency"
            x.write_binary(args[0], [1000000].pack("Q<"))
          else
            unsupported
          end
        end
      else
        unsupported
      end
    end

    alias Call call
    alias [] call

    private
    def unsupported
      message = "Unsupported Windows function: #{@dll}!#{@function}"
      ThreeDSDisplayCompat.log(message)
      ThreeDSWin32Extras.api("Unsupported", @dll, @function)
      ThreeDSDisplayCompat.log(caller(1, 5).join(" | "))
      raise NotImplementedError, message
    end
  end
end

unless Object.const_defined?(:Win32API, false)
  Object.const_set(:Win32API, ThreeDSDisplayCompat::DisplayAPI)
end
if defined?(Graphics)
  adapter = Object.const_get(:Win32API)
  Graphics.const_set(:Win32API, adapter) unless Graphics.const_defined?(:Win32API, false)
  graphics_singleton = class << Graphics; self; end
  graphics_singleton.const_set(:Win32API, adapter) unless graphics_singleton.const_defined?(:Win32API, false)
end
ThreeDSDisplayCompat.log("Display adapter loaded")
