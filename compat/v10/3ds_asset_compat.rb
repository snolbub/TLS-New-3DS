# Lazy, case-insensitive asset-path fallback for a runtime with pathCache off.
# This resolves existing game files only. No replacement art, music, or
# substitute game data is generated, extracted, or included.
module ThreeDSAssetCompat
  IMAGE_EXTS = %w[.png .jpg .jpeg .bmp .gif .webp].freeze
  AUDIO_EXTS = %w[.ogg .oga .wav .mp3 .mid .midi .flac .opus].freeze
  @known = {}
  @stems = Hash.new { |h,k| h[k] = [] }
  @directories = {}
  @resolved = {}
  @reported = {}

  def self.report_once(message)
    return if @reported[message]
    @reported[message] = true
    ThreeDSWin32Extras.report("Asset resolver: #{message}")
  rescue StandardError
    nil
  end

  def self.root
    ThreeDSWin32Extras.root
  end

  def self.normalize(path)
    return nil unless path.is_a?(String)
    clean = path.gsub("\\", "/").sub(/\A\.\//, "")
    return nil if clean.empty? || clean.include?("\0") || clean.include?(":") || clean.start_with?("/")
    pieces = clean.split("/")
    return nil if pieces.any? { |p| p.empty? || p == "." || p == ".." }
    return nil unless %w[graphics audio].include?(pieces[0].to_s.downcase)
    clean
  rescue StandardError
    nil
  end

  def self.extensions(kind)
    kind == :audio ? AUDIO_EXTS : IMAGE_EXTS
  end

  def self.category(path)
    path.split("/").first.to_s.downcase == "audio" ? :audio : :image
  end

  def self.stem(path)
    ext = File.extname(path)
    ext.empty? ? path : path.byteslice(0, path.bytesize - ext.bytesize)
  end

  def self.add(path)
    clean = normalize(path)
    return unless clean && extensions(category(clean)).include?(File.extname(clean).downcase)
    @known[clean.downcase] ||= clean
    key = stem(clean).downcase
    @stems[key] << clean unless @stems[key].include?(clean)
  end

  def self.load_inventory
    File.open(File.join(root, "3ds_asset_inventory.txt"), "rb") do |file|
      file.each_line do |line|
        path = line.strip.force_encoding(Encoding::UTF_8)
        next unless path.valid_encoding? && path.bytesize <= 512
        add(path)
      end
    end
    report_once("Loaded #{@known.size} supplied asset filenames.")
  rescue StandardError => e
    report_once("Inventory unavailable (#{e.class}); trying lazy directory lookup.")
  end

  def self.list_directory(relative)
    key = relative.downcase
    return @directories[key] if @directories.key?(key)
    path = relative.empty? ? root : File.join(root, relative)
    @directories[key] = Dir.entries(path).reject { |name| name == "." || name == ".." }
  rescue StandardError
    @directories[key] = []
  end

  def self.loose_matches(clean, kind)
    parts = clean.split("/")
    name = parts.pop
    relative = ""
    parts.each do |part|
      entries = list_directory(relative)
      # Use the actual SD-card spelling rather than assuming Windows case.
      actual = entries.find { |item| item == part } ||
               entries.find { |item| item.downcase == part.downcase }
      return [] unless actual
      relative = relative.empty? ? actual : relative + "/" + actual
    end
    ext = File.extname(name).downcase
    entries = list_directory(relative)
    names = if !extensions(kind).include?(ext)
      entries.select do |item|
        extensions(kind).include?(File.extname(item).downcase) &&
          stem(item).downcase == name.downcase
      end
    else
      entries.select { |item| item.downcase == name.downcase }
    end
    names.sort_by! { |item| [extensions(kind).index(File.extname(item).downcase) || 99, item] }
    names.map { |item| relative + "/" + item }
  rescue StandardError
    []
  end

  def self.inventory_matches(clean, kind)
    ext = File.extname(clean)
    if extensions(kind).include?(ext.downcase)
      value = @known[clean.downcase]
      value ? [value] : []
    else
      @stems[clean.downcase].sort_by { |item| extensions(kind).index(File.extname(item).downcase) || 99 }
    end
  rescue StandardError
    []
  end

  def self.physical?(path)
    File.file?(File.join(root, path))
  rescue StandardError
    false
  end

  def self.candidates(clean, kind)
    # Exact inventory match and real directory spelling first.
    result = inventory_matches(clean, kind) + loose_matches(clean, kind)
    result << clean
    ext = File.extname(clean)
    unless extensions(kind).include?(ext.downcase)
      extensions(kind).each { |suffix| result << clean + suffix }
      # Some older RGSS archives retain an uppercase extension.
      extensions(kind).first(2).each { |suffix| result << clean + suffix.upcase }
    end
    result.uniq.first(16)
  end

  def self.open_existing(path, kind)
    clean = normalize(path)
    return yield(path) unless clean && category(clean) == kind
    key = [kind, clean]
    cached = @resolved[key]
    if cached
      begin
        return yield(cached)
      rescue Errno::ENOENT
        @resolved.delete(key)
      end
    end

    names = inventory_matches(clean, kind)
    # Most requests match our inventory directly. Avoid opening and listing
    # multiple SD-card directories unless the fast lookup actually fails.
    fast_path = names.find { |name| physical?(name) }
    if fast_path
      begin
        result = yield(fast_path)
        @resolved.shift if @resolved.size >= 1024
        @resolved[key] = fast_path
        report_once("Resolved #{clean} -> #{fast_path}") if fast_path != path
        return result
      rescue Errno::ENOENT
        # The native archive loader may require a different spelling.
      end
    end
    names = candidates(clean, kind)
    # For a supplied asset that is confirmed on the SD card, start with its
    # actual filename and extension to avoid needless failing engine lookups.
    confirmed = names.find { |name| name != clean && physical?(name) }
    order = [confirmed, path] + names
    original_error = nil
    tried = []
    order.compact.uniq.each do |name|
      tried << name
      begin
        result = yield(name)
        @resolved.shift if @resolved.size >= 1024
        @resolved[key] = name
        report_once("Resolved #{clean} -> #{name}") if name != path
        return result
      rescue Errno::ENOENT => error
        original_error ||= error
      end
    end
    report_once("Unresolved #{clean}; tried #{tried.join(' | ')}")
    # Native ENOENT messages often omit the requested asset entirely. Keep
    # the original error class/backtrace but identify the logical path so
    # a missing installation can be distinguished from a rendering fault.
    if original_error
      raise original_error, "Missing #{kind} asset: #{clean} (#{tried.length} paths tried)", original_error.backtrace
    end
    yield(path)
  end

  @audio_probes = {}
  def self.audio_probe(path, type)
    return if @audio_probes.size >= 12 || @audio_probes[path]
    @audio_probes[path] = true
    report_once("Audio request #{type}: #{path}; loose file=#{physical?(path)} (archive files may also exist)")
  end

  module BitmapFallback
    def new(*args, &block)
      if args.length == 1 && args[0].is_a?(String)
        ThreeDSAssetCompat.open_existing(args[0], :image) { |name| super(name, &block) }
      else
        super
      end
    end
  end

  module AudioFallback
    def bgm_play(name, *args, &block)
      ThreeDSAssetCompat.open_existing(name, :audio) do |path|
        ThreeDSAssetCompat.audio_probe(path, :BGM)
        super(path, *args, &block)
      end
    end
    def bgs_play(name, *args, &block)
      ThreeDSAssetCompat.open_existing(name, :audio) do |path|
        ThreeDSAssetCompat.audio_probe(path, :BGS)
        super(path, *args, &block)
      end
    end
    def me_play(name, *args, &block)
      ThreeDSAssetCompat.open_existing(name, :audio) { |path| super(path, *args, &block) }
    end
    def se_play(name, *args, &block)
      ThreeDSAssetCompat.open_existing(name, :audio) { |path| super(path, *args, &block) }
    end
  end

  module TransitionFallback
    def transition(*args, &block)
      if args.size >= 2 && args[1].is_a?(String) && !args[1].empty?
        ThreeDSAssetCompat.open_existing(args[1], :image) do |path|
          converted = args.dup
          converted[1] = path
          super(*converted, &block)
        end
      else
        super
      end
    end
  end

  def self.install
    load_inventory
    # Installation is scoped to known asset-loading APIs, not Ruby File/Dir.
    if defined?(Bitmap)
      Bitmap.singleton_class.prepend(BitmapFallback)
      report_once("Bitmap filename fallback enabled.")
    end
    if defined?(Audio)
      Audio.singleton_class.prepend(AudioFallback)
      report_once("Audio filename fallback enabled.")
    end
    if defined?(Graphics)
      Graphics.singleton_class.prepend(TransitionFallback)
    end
    icon = inventory_matches("Graphics/System/Iconset", :image).first
    report_once("Icon sheet candidate: #{icon || 'none'}; loose file present=#{icon ? physical?(icon) : false}")
  rescue StandardError => error
    report_once("Installation failed: #{error.class}")
  end
end

ThreeDSAssetCompat.install
