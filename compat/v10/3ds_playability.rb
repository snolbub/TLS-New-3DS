# 3DS performance and navigation adapters. No game content is included.
# All changes are in memory; this file does not edit the original archive.
module ThreeDSPlayability
  DIRECTIONS = [:UP, :DOWN, :LEFT, :RIGHT].freeze
  VK_DIRECTION = {0x26=>:UP, 0x28=>:DOWN, 0x25=>:LEFT, 0x27=>:RIGHT}.freeze
  FIRST_REPEAT_US = 420_000
  NEXT_REPEAT_US = 150_000
  REPORT_INTERVAL_US = 5_000_000
  @installed = false
  @states = {}
  @frame = 0
  @frames = 0
  @input_count = 0
  @input_time = 0
  @render_time = 0
  @longest = 0
  @seen_maps = {}
  @report_count = 0

  def self.report(message)
    ThreeDSWin32Extras.report("Playability: #{message}")
  rescue StandardError
    nil
  end

  def self.now
    ThreeDSWin32Extras.microseconds
  end

  def self.direction(key)
    return key if DIRECTIONS.include?(key)
    return VK_DIRECTION[key] if key.is_a?(Integer)
    return direction(key[0]) if key.is_a?(Array) && key.size == 1
    nil
  end

  # Pure state transition: a fresh press generates exactly one edge. A held
  # direction repeats at real-time intervals, not every two game updates.
  # Low frame rates never cause a burst of catch-up events.
  def self.advance(state, pressed, time, frame)
    if !pressed
      state[:held] = false
      state[:next] = nil
      state[:edge] = nil
      state[:event] = nil
      state[:used] = nil
    elsif !state[:held]
      state[:held] = true
      state[:edge] = frame
      state[:event] = frame
      state[:used] = nil
      state[:next] = time + FIRST_REPEAT_US
    elsif time >= state[:next] && state[:event] != frame
      state[:event] = frame
      state[:used] = nil
      state[:next] = time + NEXT_REPEAT_US
    end
    state
  end

  def self.sample
    @frame = Graphics.frame_count
    t = now
    DIRECTIONS.each do |d|
      # The game's press? excludes the initial trigger frame, so use both
      # current press and the native captured logical button.
      pressed = ThreeDSWin32Input.logical(d) || Input.press?(d)
      pressed ||= @raw_trigger.call(d) if @raw_trigger
      state = (@states[d] ||= {})
      advance(state, !!pressed, t, @frame)
    end
  end

  def self.edge?(d)
    st = @states[d]
    !!(st && st[:edge] == Graphics.frame_count)
  end

  def self.repeat?(d)
    st = @states[d]
    return false unless st && st[:event] == Graphics.frame_count
    # Keep standard same-frame semantics for other consumers; cursor handlers
    # get exactly one repeat per direction to avoid double menu steps.
    if @in_cursor
      return false if st[:used] == st[:event]
      st[:used] = st[:event]
    end
    true
  end

  def self.cursor
    outer = @in_cursor
    @in_cursor = true
    yield
  ensure
    @in_cursor = outer
  end

  def self.record_input(duration)
    @input_count += 1
    @input_time += duration
  end

  def self.record_frame(duration)
    t = now
    @start ||= t
    @frames += 1
    @render_time += duration
    @longest = [@longest, duration].max
    elapsed = t - @start
    return unless elapsed >= REPORT_INTERVAL_US
    if @report_count < 80
      scene = defined?(SceneManager) && SceneManager.scene
      fps = (@frames * 1_000_000.0 / elapsed).round(1)
      render = (@render_time / [@frames, 1].max / 1000.0).round(1)
      input = (@input_time / [@input_count, 1].max / 1000.0).round(1)
      report("FPS=#{fps}; Graphics.update avg=#{render}ms max=#{(@longest/1000.0).round(1)}ms; Input.update avg=#{input}ms; scene=#{scene ? scene.class : 'none'}; logical=#{Graphics.width}x#{Graphics.height}")
      # Native profiler exposed by the upstream runtime, if available.
      if defined?(RMXP3DSProfile) && RMXP3DSProfile.respond_to?(:read)
        begin
          value = RMXP3DSProfile.read
          report("Native frame profile: #{value.inspect.byteslice(0,500)}")
        rescue StandardError
        end
      end
      @report_count += 1
    end
    @start = t
    @frames = @input_count = @input_time = @render_time = @longest = 0
  rescue StandardError
    nil
  end

  def self.prepoll_native?
    @prepoll_native
  end

  module InputTiming
    def update(*args, &block)
      started = ThreeDSPlayability.now
      ThreeDSWin32Input.begin_poll(ThreeDSPlayability.prepoll_native?)
      result = super
      ThreeDSPlayability.sample
      result
    ensure
      ThreeDSWin32Input.end_poll
      ThreeDSPlayability.record_input(ThreeDSPlayability.now - started) if started
    end

    def repeat?(key, *args, &block)
      d = ThreeDSPlayability.direction(key)
      d ? ThreeDSPlayability.repeat?(d) : super
    end

    def trigger?(key, *args, &block)
      d = ThreeDSPlayability.direction(key)
      d ? ThreeDSPlayability.edge?(d) : super
    end
  end

  module CursorTiming
    def process_cursor_move(*args, &block)
      ThreeDSPlayability.cursor { super }
    end
  end

  module GraphicsTiming
    def update(*args, &block)
      started = ThreeDSPlayability.now
      result = super
      ThreeDSPlayability.record_frame(ThreeDSPlayability.now - started)
      result
    end
  end

  # Hide only the optional fog plane, not map tiles, pictures, characters,
  # dialogue, game-state fog changes, weather, or other screen effects.
  # User can restore normal fog using a marker file.
  module FogLowCost
    def update(*args, &block)
      self.visible = false
      nil
    end
  end

  def self.inspect_map(spriteset)
    return unless defined?($game_map) && $game_map
    id = $game_map.map_id
    return if @seen_maps[id]
    @seen_maps[id] = true
    return if @seen_maps.size > 40
    tilemap = spriteset.instance_variable_get(:@tilemap)
    tileset = $game_map.tileset
    names = tileset && tileset.respond_to?(:tileset_names) ? tileset.tileset_names : []
    bitmaps = tilemap && tilemap.respond_to?(:bitmaps) ? tilemap.bitmaps : nil
    report("Map #{id}: #{$game_map.width}x#{$game_map.height}, tilemap=#{tilemap ? tilemap.class : 'none'}, tileset slots=#{names.size}")
    parallax = spriteset.instance_variable_get(:@parallax)
    parallax_bitmap = parallax && parallax.respond_to?(:bitmap) ? parallax.bitmap : nil
    parallax_dims = parallax_bitmap && !parallax_bitmap.disposed? ? "#{parallax_bitmap.width}x#{parallax_bitmap.height}" : "none"
    report("Map #{id}: parallax bitmap=#{parallax_dims}")
    names.each_with_index do |name, index|
      next if name.to_s.empty?
      bitmap = bitmaps && bitmaps[index]
      dims = bitmap && !bitmap.disposed? ? "#{bitmap.width}x#{bitmap.height}" : "none"
      loose = ThreeDSAssetCompat.inventory_matches("Graphics/Tilesets/" + name, :image).any? { |p| ThreeDSAssetCompat.physical?(p) }
      report("Map #{id} slot #{index}: #{name}; loaded bitmap=#{dims}; loose inventory match=#{loose}")
    end
  rescue StandardError => e
    report("Map diagnostic unavailable: #{e.class}")
  end

  module MapProbe
    def initialize(*args, &block)
      super
      ThreeDSPlayability.inspect_map(self)
    end
  end

  def self.self_check
    st = {}
    advance(st,true,0,1)
    a = st[:event] == 1 && st[:edge] == 1
    advance(st,true,100_000,2)
    b = st[:event] != 2
    advance(st,true,500_000,3)
    c = st[:event] == 3 && st[:edge] != 3
    advance(st,true,510_000,3)
    d = st[:next] == 650_000
    advance(st,false,515_000,4)
    advance(st,true,520_000,5)
    e = st[:event] == 5 && st[:edge] == 5
    report("Direction timing self-check: #{[a,b,c,d,e].count(true)}/5 passed")
  end

  def self.installed?
    @installed
  end

  def self.install
    return if @installed
    @installed = true
    self_check
    if defined?(Input)
      @raw_trigger = Input.method(:trigger?) if Input.respond_to?(:trigger?)
      # Native Input.update itself already polls. Polling it twice consumes
      # one-frame confirm/cancel/shoulder trigger edges. Only pre-poll when
      # a separate compatibility update method must read the Win32 state.
      @prepoll_native = !ThreeDSWin32Input.native_update_method?(Input.method(:update))
      Input.singleton_class.prepend(InputTiming)
    end
    Window_Selectable.prepend(CursorTiming) if defined?(Window_Selectable)
    Graphics.singleton_class.prepend(GraphicsTiming) if defined?(Graphics)
    if defined?(Plane_Fog)
      if File.file?(File.join(ThreeDSWin32Extras.root, "3ds_enable_fog.txt"))
        report("Original fog rendering enabled by marker")
      else
        Plane_Fog.prepend(FogLowCost)
        report("Optional fog plane hidden for map visibility and reduced rendering cost")
      end
    end
    Spriteset_Map.prepend(MapProbe) if defined?(Spriteset_Map)
    report("Late hooks installed before main game loop; original gameplay data unchanged")
  rescue StandardError => e
    report("Hook installation failed safely: #{e.class}")
  end

  # mkxp-z populates script entry[3] before preloads. Insert just our own
  # install call before Main, after the game's Input/Window aliases exist.
  # No original game source is copied into the patch or rewritten on disk.
  def self.schedule
    scripts = defined?($RGSS_SCRIPTS) ? $RGSS_SCRIPTS : nil
    entry = scripts && scripts.find { |item| item.is_a?(Array) && item[1].to_s == "Main" }
    source = entry && ThreeDSSyntaxPreflight.source_for(entry)
    unless source.is_a?(String)
      report("Main script source unavailable; late hooks NOT installed")
      return
    end
    candidate = "ThreeDSPlayability.install\n" + source
    if defined?(RubyVM::InstructionSequence)
      RubyVM::InstructionSequence.compile(candidate, "3ds_main_hook", "3ds_main_hook", 1)
    end
    if source.frozen? || !source.equal?(entry[3])
      entry[3] = candidate
    else
      source.replace(candidate)
    end
    report("Main hook scheduled")
  rescue StandardError, SyntaxError => e
    report("Main hook not scheduled: #{e.class}")
  end
end
ThreeDSPlayability.schedule
