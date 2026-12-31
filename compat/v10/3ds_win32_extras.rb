# Generic Windows profile, timing, input and API inventory helpers for RGSS.
# No original game source is exported, and no Windows DLL is executed.
module ThreeDSWin32Extras
  ROOT = "sdmc:/rmxp3ds/games/TLS"
  MAX_INI = 262144
  REPORT = "3ds_compat_report.txt"
  @seen = {}
  @report_enabled = false
  begin
    @native_press = Input.method(:press?) if defined?(Input)
  rescue StandardError
    @native_press = nil
  end

  def self.root
    return @root if @root
    candidates = [ROOT]
    begin
      candidates << Dir.pwd
    rescue StandardError
    end
    @root = candidates.find { |p| File.file?(File.join(p, "Game.ini")) } || ROOT
  end

  def self.report_start
    File.open(File.join(root, REPORT), "wb") do |f|
      f.write("3DS Windows compatibility v10\n")
      f.write("Ruby #{RUBY_VERSION}\n")
      f.write("Only API names are reported; script content is not exported.\n")
    end
    @report_enabled = true
  rescue StandardError => e
    $stderr.puts("[3DS compatibility] Cannot open report: #{e.class}")
  end

  def self.report(message)
    return unless @report_enabled
    File.open(File.join(root, REPORT), "ab") { |f| f.write(message.to_s + "\n") }
  rescue StandardError
    @report_enabled = false
  end

  def self.api(kind, dll, function)
    dll, function = dll.to_s, function.to_s
    return unless /\A[A-Za-z0-9_.-]{1,80}\z/n.match(dll.b)
    return unless /\A[A-Za-z0-9_@?]{1,100}\z/n.match(function.b)
    label = "#{kind}: #{dll}!#{function}"
    return if @seen[label]
    @seen[label] = true
    report(label)
  rescue StandardError
    nil
  end

  def self.scan
    scripts = defined?($RGSS_SCRIPTS) ? $RGSS_SCRIPTS : nil
    unless scripts.is_a?(Array)
      report("Static scan unavailable at preload; runtime declarations will be logged.")
      return
    end
    if !defined?(Zlib::Inflate)
      begin
        require "zlib"
      rescue LoadError, NotImplementedError, StandardError
      end
    end
    scanned = 0
    skipped = 0
    pattern = /Win32API\s*\.\s*new\s*\(?\s*['"]([A-Za-z0-9_.-]{1,80})['"]\s*,\s*['"]([A-Za-z0-9_@?]{1,100})['"]/n
    scripts.each do |entry|
      next unless entry.is_a?(Array)
      begin
        source = entry[3]
        if !source.is_a?(String) && defined?(Zlib::Inflate) &&
           entry[2].is_a?(String) && entry[2].bytesize <= 131072
          source = Zlib::Inflate.inflate(entry[2])
        end
        if source.is_a?(String) && source.bytesize <= 4194304
          scanned += 1
          binary = source.b
          binary.scan(pattern) { |dll, fn| api("Static", dll, fn) }
          binary.scan(/\b(?:DL|Fiddle)(?:::[A-Za-z_][A-Za-z0-9_]*){1,3}(?:\.[A-Za-z_][A-Za-z0-9_]*[!?=]?)?/n) do |name|
            label = "Legacy reference: #{name}"
            unless @seen[label]
              @seen[label] = true
              report(label)
            end
          end
          binary.scan(/\b(?:DL|Fiddle)\.[A-Za-z_][A-Za-z0-9_]*[!?=]?/n) do |name|
            label = "Legacy reference: #{name}"
            unless @seen[label]
              @seen[label] = true
              report(label)
            end
          end
        else
          skipped += 1
        end
      rescue StandardError
        skipped += 1
      end
    end
    report("Static scan: #{scanned} readable script entries, #{skipped} skipped.")
  rescue StandardError => e
    report("Static scan unavailable: #{e.class}")
  end

  def self.null_pointer?(value)
    value.nil? || value == 0
  end

  def self.text(value, wide = false)
    return nil if null_pointer?(value)
    source = value.to_s.b
    if wide
      source = source.byteslice(0, source.bytesize - source.bytesize % 2)
      source = source.force_encoding(Encoding::UTF_16LE)
      source.encode(Encoding::UTF_8, :invalid => :replace, :undef => :replace).split("\0", 2).first.to_s.b
    else
      source.split("\0", 2).first.to_s.b
    end
  rescue StandardError
    nil
  end

  def self.encoded(value, wide)
    s = value.to_s
    return s.b unless wide
    s.dup.force_encoding(Encoding::UTF_8).encode(Encoding::UTF_16LE,
      :invalid => :replace, :undef => :replace).b
  end

  # Write into the caller's actual mutable string, with Windows-style NUL
  # termination and return length. No capacity beyond the supplied buffer is used.
  def self.put(buffer, capacity, value, wide = false, multi = false)
    return 0 unless buffer.is_a?(String)
    unit = wide ? 2 : 1
    zero = "\0" * unit
    n = [[capacity.to_i, 0].max, buffer.bytesize / unit, 65536].min
    return 0 if n < 1
    if multi
      items = value.is_a?(Array) ? value : []
      body = items.map { |s| encoded(s, wide) }.join(zero)
      body += zero unless items.empty?
      if body.bytesize + unit <= n * unit && (!items.empty? || n >= 2)
        count = body.bytesize / unit
        data = items.empty? ? zero * 2 : body + zero
      elsif n >= 2
        count = n - 2
        data = body.byteslice(0, count * unit).to_s + zero * 2
      else
        count, data = 0, zero
      end
    else
      body = encoded(value, wide)
      count = [body.bytesize / unit, n - 1].min
      data = body.byteslice(0, count * unit).to_s + zero
    end
    data.each_byte.with_index { |byte, index| buffer.setbyte(index, byte) }
    count
  rescue StandardError
    0
  end

  def self.ini_path(value, wide = false)
    raw = text(value, wide)
    return nil if raw.nil? || raw.empty?
    raw = raw.gsub("\\", "/")
    [root, ROOT, "/rmxp3ds/games/TLS"].uniq.each do |prefix|
      if raw.downcase.start_with?(prefix.downcase + "/")
        raw = raw.byteslice(prefix.bytesize + 1..-1)
        break
      end
    end
    raw = raw.sub(/\A\.\//, "")
    parts = raw.split("/")
    return nil if raw.start_with?("/") || raw.include?(":") ||
      parts.empty? || parts.any? { |p| p.empty? || p == "." || p == ".." } ||
      !raw.downcase.end_with?(".ini")
    File.join(root, *parts)
  rescue StandardError
    nil
  end

  def self.read_ini(path)
    return {} unless path
    sidecar = path + ".3ds-profile"
    source = File.file?(sidecar) ? sidecar : path
    return {} unless File.file?(source)
    raise IOError, "INI too large" if File.size(source) > MAX_INI
    result = {}
    current = nil
    File.open(source, "rb") do |f|
      f.each_line do |line|
        line = line.b.strip
        next if line.empty? || line.start_with?(";", "#")
        if (match = /\A\[([^\]]+)\]\z/n.match(line))
          name = match[1].strip
          current = result[name.downcase] ||= [name, {}]
        elsif current && line.include?("=")
          key, value = line.split("=", 2).map { |s| s.to_s.strip }
          if value.bytesize >= 2 && ((value.start_with?('"') && value.end_with?('"')) ||
                                    (value.start_with?("'") && value.end_with?("'")))
            value = value.byteslice(1, value.bytesize - 2)
          end
          current[1][key.downcase] = [key, value] unless key.empty?
        end
      end
    end
    result
  end

  def self.clean_field?(s)
    s.is_a?(String) && !s.empty? && !s.include?("\n") && !s.include?("\r") &&
      !s.include?("\0")
  end

  def self.lookup(table, section, key, default)
    entry = section && table[section.downcase]
    pair = entry && key && entry[1][key.downcase]
    pair ? pair[1] : default
  end

  def self.write_ini(path, data)
    return 0 unless path
    content = "".b
    data.each_value do |entry|
      content << "[" << entry[0] << "]\r\n"
      entry[1].each_value { |pair| content << pair[0] << "=" << pair[1] << "\r\n" }
      content << "\r\n"
    end
    return 0 if content.bytesize > MAX_INI
    sidecar = path + ".3ds-profile"
    # Keep the original configuration completely untouched.
    File.open(sidecar, "wb") { |f| f.write(content) }
    1
  rescue StandardError => e
    report("Profile write failed: #{e.class}")
    0
  end

  def self.profile(function, name, args)
    wide = name.end_with?("W")
    case function
    when "GetPrivateProfileString"
      section, key, default = args[0, 3].map { |v| text(v, wide) }
      table = read_ini(ini_path(args[5], wide))
      if section.nil?
        put(args[3], args[4], table.values.map { |row| row[0] }, wide, true)
      elsif key.nil?
        entry = table[section.downcase]
        put(args[3], args[4], entry ? entry[1].values.map { |row| row[0] } : [], wide, true)
      else
        put(args[3], args[4], lookup(table, section, key, default.to_s.rstrip), wide)
      end
    when "GetPrivateProfileInt"
      table = read_ini(ini_path(args[3], wide))
      value = lookup(table, text(args[0], wide), text(args[1], wide), nil)
      return args[2].to_i & 0xffffffff if value.nil?
      digits = value[/\A[+-]?(?:0[xX][0-9a-fA-F]+|[0-9]+)/n]
      number = digits ? (digits =~ /0[xX]/ ? digits.to_i(16) : digits.to_i(10)) : 0
      number & 0xffffffff
    when "GetPrivateProfileSectionNames"
      table = read_ini(ini_path(args[2], wide))
      put(args[0], args[1], table.values.map { |row| row[0] }, wide, true)
    when "GetPrivateProfileSection"
      table = read_ini(ini_path(args[3], wide))
      section = text(args[0], wide)
      entry = section && table[section.downcase]
      pairs = entry ? entry[1].values.map { |pair| pair[0] + "=" + pair[1] } : []
      put(args[1], args[2], pairs, wide, true)
    when "WritePrivateProfileString"
      section, key, value = args[0, 3].map { |v| text(v, wide) }
      path = ini_path(args[3], wide)
      return 0 unless path
      # Null section/key/value is Windows' cache flush request; our writes are immediate.
      return 1 if section.nil? && key.nil? && value.nil?
      return 0 unless clean_field?(section) && !section.include?("]")
      table = read_ini(path)
      if key.nil?
        table.delete(section.downcase)
      else
        return 0 unless clean_field?(key) && !key.include?("=")
        entry = table[section.downcase] ||= [section, {}]
        if value.nil?
          entry[1].delete(key.downcase)
        else
          return 0 if value.include?("\r") || value.include?("\n")
          entry[1][key.downcase] = [key, value]
        end
      end
      write_ini(path, table)
    end
  rescue StandardError => e
    report("INI function #{function} failed: #{e.class}")
    if function == "GetPrivateProfileString"
      put(args[3], args[4], text(args[2], wide).to_s.rstrip, wide)
    elsif function == "GetPrivateProfileInt"
      args[2].to_i & 0xffffffff
    else
      0
    end
  end

  PROFILE_FUNCS = %w[GetPrivateProfileString GetPrivateProfileInt
    GetPrivateProfileSectionNames GetPrivateProfileSection WritePrivateProfileString]

  def self.microseconds
    (Process.clock_gettime(Process::CLOCK_MONOTONIC) * 1000000).to_i
  rescue StandardError
    (Time.now.to_f * 1000000).to_i
  end

  def self.write_binary(buffer, data)
    return 0 unless buffer.is_a?(String) && buffer.bytesize >= data.bytesize
    data.each_byte.with_index { |byte, index| buffer.setbyte(index, byte) }
    1
  rescue StandardError
    0
  end

  # Common RGSS actions only; the port remains responsible for physical button mapping.
  KEY_ACTIONS = {0x25 => :LEFT, 0x26 => :UP, 0x27 => :RIGHT, 0x28 => :DOWN,
    0x0d => :C, 0x20 => :C, 0x1b => :B, 0x10 => :A, 0x11 => :CTRL,
    0x12 => :ALT}
  def self.key_down?(key)
    action = KEY_ACTIONS[key.to_i]
    action && @native_press && @native_press.call(action)
  rescue StandardError
    false
  end

  def self.keyboard(buffer)
    return 0 unless buffer.is_a?(String) && buffer.bytesize >= 256
    256.times { |index| buffer.setbyte(index, key_down?(index) ? 128 : 0) }
    1
  rescue StandardError
    0
  end
end

ThreeDSWin32Extras.report_start
ThreeDSWin32Extras.scan
