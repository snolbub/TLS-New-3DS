# Generic 3DS input compatibility for Win32 keyboard and XInput queries.
# Uses mkxp-z native input methods captured before game scripts redefine them.
module ThreeDSWin32Input
  @methods = {}
  def self.capture(key, object, name)
    @methods[key] = object.method(name) if object && object.respond_to?(name)
  rescue StandardError
    nil
  end
  if defined?(Input)
    capture(:logical, Input, :press?)
    capture(:native_update, Input, :update)
    capture(:raw_key, Input, :pressex?)
    if defined?(Input::Controller)
      capture(:pad_button, Input::Controller, :pressex?)
      capture(:pad_connected, Input::Controller, :connected?)
      capture(:left, Input::Controller, :axes_left)
      capture(:right, Input::Controller, :axes_right)
      capture(:triggers, Input::Controller, :axes_trigger)
    end
  end
  ThreeDSWin32Extras.report("Native input methods: #{@methods.keys.join(', ')}")

  def self.native(key, *args)
    method = @methods[key]
    method ? method.call(*args) : nil
  rescue StandardError
    nil
  end

  def self.logical(action)
    return false unless action
    if @logical_snapshot
      return @logical_snapshot[action] if @logical_snapshot.key?(action)
      @logical_snapshot[action] = !!native(:logical, action)
    else
      !!native(:logical, action)
    end
  end

  # Standard US layout. Scan codes are PC set-1 codes, including E0 prefixes.
  VK_SCAN = {
    0x1b=>0x01, 0x08=>0x0e, 0x09=>0x0f, 0x0d=>0x1c,
    0x10=>0x2a, 0xa0=>0x2a, 0xa1=>0x36,
    0x11=>0x1d, 0xa2=>0x1d, 0xa3=>0xe01d,
    0x12=>0x38, 0xa4=>0x38, 0xa5=>0xe038,
    0x14=>0x3a, 0x20=>0x39,
    0xbd=>0x0c, 0xbb=>0x0d, 0xdb=>0x1a, 0xdd=>0x1b,
    0xba=>0x27, 0xde=>0x28, 0xc0=>0x29, 0xdc=>0x2b,
    0xbc=>0x33, 0xbe=>0x34, 0xbf=>0x35, 0xe2=>0x56,
    0x24=>0xe047, 0x26=>0xe048, 0x21=>0xe049,
    0x25=>0xe04b, 0x27=>0xe04d, 0x23=>0xe04f,
    0x28=>0xe050, 0x22=>0xe051, 0x2d=>0xe052, 0x2e=>0xe053,
    0x5b=>0xe05b, 0x5c=>0xe05c, 0x5d=>0xe05d,
    0x90=>0x45, 0x91=>0x46, 0x6a=>0x37, 0x6b=>0x4e,
    0x6d=>0x4a, 0x6e=>0x53, 0x6f=>0xe035,
    0x60=>0x52, 0x61=>0x4f, 0x62=>0x50, 0x63=>0x51,
    0x64=>0x4b, 0x65=>0x4c, 0x66=>0x4d, 0x67=>0x47,
    0x68=>0x48, 0x69=>0x49, 0x7a=>0x57, 0x7b=>0x58
  }
  "1234567890".bytes.each_with_index { |vk, i| VK_SCAN[vk] = 0x02 + i }
  "QWERTYUIOP".bytes.each_with_index { |vk, i| VK_SCAN[vk] = 0x10 + i }
  "ASDFGHJKL".bytes.each_with_index { |vk, i| VK_SCAN[vk] = 0x1e + i }
  "ZXCVBNM".bytes.each_with_index { |vk, i| VK_SCAN[vk] = 0x2c + i }
  10.times { |i| VK_SCAN[0x70+i] = 0x3b+i }
  VK_SCAN.freeze
  SCAN_VK = VK_SCAN.invert.freeze
  GENERIC_MODIFIERS = {0xa0=>0x10, 0xa1=>0x10, 0xa2=>0x11, 0xa3=>0x11,
                       0xa4=>0x12, 0xa5=>0x12}.freeze
  PUNCTUATION = {
    0xba=>[";",":"], 0xbb=>["=","+"], 0xbc=>[",","<"],
    0xbd=>["-","_"], 0xbe=>[".",">"], 0xbf=>["/","?"],
    0xc0=>["`","~"], 0xdb=>["[","{"], 0xdc=>["\\","|"],
    0xdd=>["]","}"], 0xde=>["'","\""], 0xe2=>["\\","|"]
  }.freeze

  # Fallback logical navigation for a build which exposes the 3DS controls
  # as RGSS keys rather than a physical SDL gamepad. Do not emit both Z and
  # Return (or both X and Escape) for a single confirm/cancel.
  LOGICAL_KEYS = {
    0x25=>:LEFT, 0x26=>:UP, 0x27=>:RIGHT, 0x28=>:DOWN,
    0x0d=>:C, 0x1b=>:B, 0x10=>:A,
    0x21=>:L, 0x22=>:R, 0x11=>:CTRL, 0x12=>:ALT,
    0x74=>:F5, 0x75=>:F6, 0x76=>:F7, 0x77=>:F8, 0x78=>:F9
  }.freeze
  def self.key_down?(vk)
    vk = vk.to_i
    return true if @methods[:raw_key] && VK_SCAN.key?(vk) && native(:raw_key, vk)
    logical(LOGICAL_KEYS[vk])
  end

  # On 3DS there is no Windows keyboard. Only map the actual RGSS controls.
  # Poll native input once before the game updates its keyboard and XInput
  # layers, so both see the same button state rather than one frame apart.
  ZERO_STATE = ("\0" * 256).freeze
  @poll_active = false
  def self.native_update_method?(method)
    @methods[:native_update] == method
  end

  def self.begin_poll(refresh_native = true)
    native(:native_update) if refresh_native
    @poll_active = true
    @logical_snapshot = {}
    @pad_snapshot = nil
  end

  def self.end_poll
    @poll_active = false
    @logical_snapshot = nil
    @pad_snapshot = nil
  end

  def self.keyboard(buffer)
    return 0 unless buffer.is_a?(String) && buffer.bytesize >= 256
    if defined?(ThreeDSPlayability) && !ThreeDSPlayability.installed? &&
       defined?(SceneManager) && SceneManager.respond_to?(:scene) && SceneManager.scene
      ThreeDSPlayability.install
    end
    native(:native_update) unless @poll_active
    unless @native_refresh_reported
      ThreeDSWin32Extras.report("Native input refresh: one poll per game update; no desktop keyboard scan")
      @native_refresh_reported = true
    end
    buffer[0, 256] = ZERO_STATE
    LOGICAL_KEYS.each do |vk, action|
      buffer.setbyte(vk, 128) if logical(action)
    end
    1
  rescue StandardError
    0
  end

  def self.layout
    # Stable virtual US-English layout identifier, not a host OS handle.
    0x04090409
  end

  def self.shifted?(state, *keys)
    return false unless state.is_a?(String)
    keys.any? { |vk| ((state.getbyte(vk) || 0) & 0x80) != 0 }
  end

  def self.character(vk, shift, caps = false)
    if vk >= 0x41 && vk <= 0x5a
      ((shift ^ caps) ? vk : vk + 32).chr
    elsif vk >= 0x30 && vk <= 0x39
      shift ? ")!@#$%^&*("[vk - 0x30] : vk.chr
    elsif vk >= 0x60 && vk <= 0x69
      (vk - 0x60 + 0x30).chr
    elsif PUNCTUATION.key?(vk)
      PUNCTUATION[vk][shift ? 1 : 0]
    else
      {0x20=>" ", 0x08=>"\b", 0x09=>"\t", 0x0d=>"\r",
       0x6a=>"*", 0x6b=>"+", 0x6d=>"-", 0x6e=>".", 0x6f=>"/"}[vk]
    end
  end

  def self.map_virtual_key(code, kind)
    code, kind = code.to_i, kind.to_i
    case kind
    when 0 then (VK_SCAN[code] || 0) & 0xff
    when 4 then VK_SCAN[code] || 0
    when 1, 3
      vk = SCAN_VK[code] || 0
      kind == 1 ? GENERIC_MODIFIERS.fetch(vk, vk) : vk
    when 2
      char = character(code, true)
      char = character(code, false) unless code.between?(0x41, 0x5a)
      char ? char.ord : 0
    else
      0
    end
  end

  def self.to_unicode(args)
    vk, state, buffer, capacity = args[0].to_i, args[2], args[3], args[4].to_i
    return 0 unless buffer.is_a?(String) && capacity > 0 && buffer.bytesize >= 2
    return 0 if shifted?(state, 0x11, 0xa2, 0xa3, 0x12, 0xa4, 0xa5)
    shift = shifted?(state, 0x10, 0xa0, 0xa1)
    caps = state.is_a?(String) && ((state.getbyte(0x14) || 0) & 1) != 0
    char = character(vk, shift, caps)
    return 0 unless char
    data = char.encode(Encoding::UTF_16LE).b
    return 0 if data.bytesize > [capacity * 2, buffer.bytesize].min
    ThreeDSWin32Extras.write_binary(buffer, data) == 1 ? data.bytesize / 2 : 0
  rescue StandardError
    0
  end

  PAD_BITS = [
    [0x0001,:DPAD_UP,:UP], [0x0002,:DPAD_DOWN,:DOWN],
    [0x0004,:DPAD_LEFT,:LEFT], [0x0008,:DPAD_RIGHT,:RIGHT],
    [0x0010,:START,nil], [0x0020,:BACK,nil],
    [0x0040,:LEFTSTICK,nil], [0x0080,:RIGHTSTICK,nil],
    [0x0100,:LEFTSHOULDER,:L], [0x0200,:RIGHTSHOULDER,:R],
    [0x1000,:A,:C], [0x2000,:B,:B], [0x4000,:X,:A],
    [0x8000,:Y,:X]
  ].freeze
  @packet = 0
  @previous = nil
  @pad_mode = nil

  def self.pad_available?
    !!(@methods[:logical] || @methods[:pad_button])
  end

  def self.raw_pad?
    @methods[:pad_button] && !!native(:pad_connected)
  end

  def self.axis_number(value, invert = false)
    return 0 unless value.is_a?(Numeric) && value.finite?
    val = value.to_f
    # The exposed controller axes are normalized; also accept SDL integer values.
    val = val / 32767.0 if val.abs > 1.0
    val = -val if invert
    val = [[val, -1.0].max, 1.0].min
    (val * (val < 0 ? 32768 : 32767)).round
  rescue StandardError
    0
  end

  def self.trigger_number(value)
    return 0 unless value.is_a?(Numeric) && value.finite?
    val = value.to_f
    val /= 32767.0 if val > 1.0
    ([[val, 0.0].max, 1.0].min * 255).round
  rescue StandardError
    0
  end

  def self.pad_data
    raw = raw_pad?
    mode = raw ? "native SDL controller" : "RGSS logical buttons"
    if @pad_mode != mode
      ThreeDSWin32Extras.report("XInput bridge mode: #{mode}")
      @pad_mode = mode
    end
    bits = 0
    PAD_BITS.each do |mask, button, logical_action|
      down = raw ? native(:pad_button, button) : logical(logical_action)
      bits |= mask if down
    end
    left = raw ? native(:left) : nil
    right = raw ? native(:right) : nil
    trigger = raw ? native(:triggers) : nil
    lx, ly = left.is_a?(Array) ? [axis_number(left[0]), axis_number(left[1], true)] : [0, 0]
    rx, ry = right.is_a?(Array) ? [axis_number(right[0]), axis_number(right[1], true)] : [0, 0]
    lt, rt = trigger.is_a?(Array) ? trigger.map { |v| trigger_number(v) } : [0, 0]
    [bits, lt || 0, rt || 0, lx, ly, rx, ry].pack("vCCs<s<s<s<")
  end

  def self.xinput_get(index, buffer)
    return 1167 unless index.to_i == 0 && pad_available?
    return 87 unless buffer.is_a?(String) && buffer.bytesize >= 16
    data = @poll_active ? (@pad_snapshot ||= pad_data) : pad_data
    if @previous != data
      @packet = (@packet + 1) & 0xffffffff
      @previous = data
    end
    ThreeDSWin32Extras.write_binary(buffer, [@packet].pack("V") + data) == 1 ? 0 : 87
  rescue StandardError => e
    ThreeDSWin32Extras.report("XInput state read failed: #{e.class}")
    1167
  end

  def self.xinput_set(index, vibration)
    return 1167 unless index.to_i == 0 && pad_available?
    return 87 unless vibration.is_a?(String) && vibration.bytesize >= 4
    # The New 3DS has no rumble motor; accept the request without physical output.
    0
  end

  def self.send_input(count, buffer, record_size)
    # A Windows fullscreen helper may request synthetic desktop keyboard events.
    # We handle the desktop display independently; never inject those events into
    # live gameplay or into the host OS. Valid requests are consumed locally.
    n, size = count.to_i, record_size.to_i
    return 0 unless n.between?(0, 256) && [28, 40].include?(size)
    return 0 unless buffer.is_a?(String) && buffer.bytesize >= n * size
    n
  end
end

# Small on-device self-checks; report results without interrupting startup.
begin
  checks = []
  checks << (ThreeDSWin32Input.map_virtual_key(0x41, 0) == 0x1e)
  checks << (ThreeDSWin32Input.map_virtual_key(0x1e, 1) == 0x41)
  state = "\0" * 256
  output = "\0" * 4
  checks << (ThreeDSWin32Input.to_unicode([0x41, 0x1e, state, output, 2, 0, ThreeDSWin32Input.layout]) == 1 &&
             output.getbyte(0) == 0x61 && output.getbyte(1) == 0)
  checks << ([0,0,0,0,0,0,0].pack("vCCs<s<s<s<").bytesize == 12)
  ThreeDSWin32Extras.report("Input compatibility self-checks: #{checks.count(true)}/#{checks.length}")
rescue StandardError => e
  ThreeDSWin32Extras.report("Input compatibility self-check failed: #{e.class}")
end
