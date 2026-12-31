# A minimal, bounded Ruby 1.9 DL buffer compatibility layer for RGSS.
# Addresses are virtual tokens representing Ruby strings, never native pointers.
# No native libraries, function pointers, or arbitrary address reads are allowed.
module ThreeDSLegacyDL
  MAX_BUFFER = 262144
  MAX_REGIONS = 256
  MAX_TOTAL = 2097152
  SIZEOF_CHAR = 1
  SIZEOF_SHORT = 2
  SIZEOF_INT = 4
  SIZEOF_LONG = 4
  SIZEOF_LONG_LONG = 8
  SIZEOF_FLOAT = 4
  SIZEOF_DOUBLE = 8
  SIZEOF_VOIDP = 4
  SIZEOF_SIZE_T = 4
  RUBY_FREE = 0
  class DLError < StandardError; end

  Region = Struct.new(:base, :buffer, :active)
  @regions = {}
  @by_object = {}
  @next_address = 0x6d100000

  def self.allocate_region(buffer)
    raise DLError, "Invalid DL buffer" unless buffer.is_a?(String)
    raise DLError, "DL buffer too large" if buffer.bytesize > MAX_BUFFER
    id = buffer.object_id
    base = @by_object[id]
    region = base && @regions[base]
    if region && region.active && region.buffer.equal?(buffer)
      @regions.delete(base)
      @regions[base] = region
      return region
    end
    # Keep a small LRU catalog; pointer objects also retain their own strings.
    while @regions.size >= MAX_REGIONS ||
          @regions.values.sum { |r| r.buffer.bytesize } + buffer.bytesize > MAX_TOTAL
      oldest_base, oldest = @regions.first
      break unless oldest
      @regions.delete(oldest_base)
      @by_object.delete(oldest.buffer.object_id)
    end
    base = @next_address
    @next_address += ((buffer.bytesize + 16 + 15) / 16) * 16
    if @next_address >= 0x7d000000
      # Do not reuse an existing address silently.
      raise DLError, "Virtual DL address space exhausted"
    end
    region = Region.new(base, buffer, true)
    @regions[base] = region
    @by_object[id] = base
    region
  end

  def self.find(address)
    return nil unless address.is_a?(Integer) && address >= 0x6d100000 && address < @next_address
    region = @regions[address]
    if region && region.active
      return [region, 0]
    end
    @regions.each_value do |candidate|
      offset = address - candidate.base
      if candidate.active && offset >= 0 && offset <= candidate.buffer.bytesize
        return [candidate, offset]
      end
    end
    nil
  end

  def self.malloc(size)
    CPtr.malloc(size).to_i
  end

  def self.free(address)
    ptr = address.is_a?(CPtr) ? address : CPtr.new(address)
    ptr.free!
    nil
  end

  class CPtr
    attr_reader :region, :offset

    def self.[](value)
      value.is_a?(self) ? value : new(value)
    end

    class << self
      alias to_ptr []
    end

    def self.malloc(size, _free_function = nil)
      length = Integer(size)
      raise DLError, "Invalid DL allocation size" if length < 0 || length > MAX_BUFFER
      new("\0" * length)
    end

    def initialize(value = 0, size = nil, _free_function = nil)
      if value.is_a?(CPtr)
        @region, @offset = value.region, value.offset
      elsif value.is_a?(String)
        @region, @offset = ThreeDSLegacyDL.allocate_region(value), 0
      elsif value.nil? || value == 0
        @region, @offset = nil, 0
      else
        entry = ThreeDSLegacyDL.find(Integer(value))
        raise DLError, "Unknown virtual DL pointer" unless entry
        @region, @offset = entry
      end
      @size_limit = size.nil? || size.to_i == 0 ? nil : Integer(size)
      raise DLError, "Invalid DL pointer size" if @size_limit && @size_limit < 0
    end

    def null?
      @region.nil? || !@region.active
    end

    def buffer
      raise DLError, "Null DL pointer" if null?
      @region.buffer
    end

    def size
      return 0 if null?
      max = [@region.buffer.bytesize - @offset, 0].max
      @size_limit ? [@size_limit, max].min : max
    end

    def size=(value)
      n = Integer(value)
      raise DLError, "Invalid DL pointer size" if n < 0
      @size_limit = n
    end

    def to_i
      return 0 if null?
      @region.base + @offset
    end
    alias to_int to_i
    def to_ptr; self; end

    def to_s(length = nil)
      return "" if null?
      if length.nil?
        buffer.byteslice(@offset, size).to_s.split("\0", 2).first.to_s
      else
        self[0, Integer(length)]
      end
    end

    def to_str(length = nil)
      self[0, length.nil? ? size : Integer(length)]
    end

    def check_range(start, length)
      start, length = Integer(start), Integer(length)
      raise DLError, "DL buffer access out of range" if start < 0 || length < 0 || start + length > size
      @offset + start
    end

    def [](index, length = nil)
      if length.nil?
        buffer.getbyte(check_range(index, 1))
      else
        buffer.byteslice(check_range(index, length), Integer(length)).to_s
      end
    end

    def []=(*args)
      if args.size == 2
        index, byte = args
        buffer.setbyte(check_range(index, 1), Integer(byte) & 0xff)
      elsif args.size == 3
        index, length, value = args
        length = Integer(length)
        data = value.is_a?(CPtr) ? value[0, length] : value.to_s.b
        raise DLError, "Truncated DL buffer write" if data.bytesize < length
        start = check_range(index, length)
        data.byteslice(0, length).each_byte.with_index { |byte, i| buffer.setbyte(start + i, byte) }
      else
        raise ArgumentError, "Expected index/value or index/length/value"
      end
      args.last
    end

    def +(delta)
      move(Integer(delta))
    end

    def -(delta)
      delta.is_a?(CPtr) ? to_i - delta.to_i : move(-Integer(delta))
    end

    def move(delta)
      raise DLError, "Null DL pointer" if null?
      next_offset = @offset + delta
      raise DLError, "DL pointer offset out of range" if next_offset < 0 || next_offset > @region.buffer.bytesize
      copy = self.class.allocate
      copy.instance_variable_set(:@region, @region)
      copy.instance_variable_set(:@offset, next_offset)
      copy
    end

    def ptr
      self.class.new(self[0, SIZEOF_VOIDP].unpack1("V"))
    end

    def ref
      self.class.new([to_i].pack("V"))
    end

    def free!
      @region.active = false unless @region.nil?
      nil
    end
    alias call_free free!

    # Free functions are not executed; lifetime follows the Ruby-owned buffer.
    def free; nil; end
    def free=(_function); nil; end
  end
  Pointer = CPtr

  # Recognize synthetic pointers only for known pointer argument positions.
  # This prevents ordinary integers/handles being confused with addresses.
  USER32_POINTERS = {
    "CreateWindowEx"=>[1,2,11], "CreateWindow"=>[0,1,10],
    "FindWindow"=>[0,1], "FindWindowEx"=>[2,3],
    "GetClientRect"=>[1], "GetWindowRect"=>[1], "FillRect"=>[1],
    "SendInput"=>[1], "SystemParametersInfo"=>[2],
    "GetKeyboardState"=>[0], "ToUnicodeEx"=>[2,3], "ToUnicode"=>[2,3],
    "GetCursorPos"=>[0], "GetMonitorInfo"=>[1], "GetWindowPlacement"=>[1],
    "SetWindowPlacement"=>[1], "GetWindowThreadProcessId"=>[1],
    "AdjustWindowRect"=>[0], "AdjustWindowRectEx"=>[0],
    "ClientToScreen"=>[1], "ScreenToClient"=>[1],
    "SetWindowText"=>[1]
  }.freeze
  KERNEL32_POINTERS = {
    "GetPrivateProfileString"=>[0,1,2,3,5],
    "GetPrivateProfileInt"=>[0,1,3],
    "GetPrivateProfileSectionNames"=>[0,2],
    "GetPrivateProfileSection"=>[0,1,3],
    "WritePrivateProfileString"=>[0,1,2,3],
    "QueryPerformanceCounter"=>[0], "QueryPerformanceFrequency"=>[0]
  }.freeze

  def self.pointer_positions(dll, function)
    case dll
    when "user32" then USER32_POINTERS.fetch(function, [])
    when "kernel32" then KERNEL32_POINTERS.fetch(function, [])
    when /\Axinput/ then ["XInputGetState","XInputSetState"].include?(function) ? [1] : []
    else []
    end
  end

  def self.pointer_arg(value)
    return value if value.is_a?(CPtr)
    if value.is_a?(Integer)
      entry = find(value)
      return CPtr.new(value) if entry
    end
    nil
  end

  def self.with_buffers(dll, function, original)
    args = original.dup
    views = []
    pointer_positions(dll, function).each do |index|
      next if index >= args.size
      pointer = pointer_arg(args[index])
      next unless pointer
      if pointer.null?
        args[index] = 0
      elsif pointer.offset == 0 && pointer.size == pointer.buffer.bytesize
        args[index] = pointer.buffer
      else
        temporary = pointer.to_str
        args[index] = temporary
        views << [pointer, temporary]
      end
    end
    yield(args)
  ensure
    views.each do |pointer, data|
      next if pointer.null? || data.frozen?
      n = [pointer.size, data.bytesize].min
      pointer[0,n] = data unless n == 0
    end
  end
end

# The missing legacy DL namespace is provided only when absent.
unless Object.const_defined?(:DL, false)
  Object.const_set(:DL, ThreeDSLegacyDL)
  $LOADED_FEATURES << "dl.rb" unless $LOADED_FEATURES.include?("dl.rb")
end
if defined?(Input) && !Input.const_defined?(:DL, false)
  Input.const_set(:DL, Object.const_get(:DL))
end

begin
  data = "\0" * 8
  pointer = ThreeDSLegacyDL::CPtr[data]
  pointer[0,4] = "test"
  alias_ptr = ThreeDSLegacyDL::CPtr.new(pointer.to_i + 1)
  checks = [data.byteslice(0,4) == "test", alias_ptr[0,3] == "est",
            pointer.to_i != 0, ThreeDSLegacyDL::CPtr.malloc(8).size == 8]
  ThreeDSWin32Extras.report("Legacy DL self-checks: #{checks.count(true)}/#{checks.length}")
rescue StandardError => e
  ThreeDSWin32Extras.report("Legacy DL self-check failed: #{e.class}")
end
