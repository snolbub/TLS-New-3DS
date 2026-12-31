# Generic RGSS3 capability probe; all graphics and audio are synthetic.
results = []
log = ->(line) { results << line; $stderr.puts(line) }
begin
  Graphics.resize_screen(544,416)
  viewport = Viewport.new(0,0,544,416)
  tiles = Bitmap.new(512,512)
  tiles.fill_rect(0,0,512,512,Color.new(255,20,20,255))
  tilemap = Tilemap.new(viewport)
  tilemap.bitmaps[5] = tiles
  data = Table.new(17,13,4)
  17.times { |x| 13.times { |y| data[x,y,0]=1 } }
  tilemap.flags = Table.new(8192)
  tilemap.map_data = data
  8.times { tilemap.update; Graphics.update }
  snapshot = Graphics.snap_to_bitmap
  c = snapshot.get_pixel(40,40)
  ok = c.red > 190 && c.green < 90
  log.call("TLS_TILE #{ok ? 'PASS' : 'FAIL'} pixel=#{[c.red,c.green,c.blue].inspect}")
rescue Exception => e
  log.call("TLS_TILE FAIL #{e.class}: #{e.message}")
ensure
  [snapshot,tilemap,tiles,viewport].each { |o| o.dispose if o && !o.disposed? rescue nil }
end
begin
  Audio.bgm_play("Audio/BGM/tone.wav",80,100,0)
  start = Audio.bgm_pos
  100.times { Graphics.update; Input.update }
  ending = Audio.bgm_pos
  log.call("TLS_AUDIO #{ending > start ? 'PASS' : 'FAIL'} pos=#{start}->#{ending}; position only, audibility still requires device test")
  Audio.bgm_stop
rescue Exception => e
  log.call("TLS_AUDIO FAIL #{e.class}: #{e.message}")
end
File.write("sdmc:/rmxp3ds/test/tls-probe.txt", (results + ["TLS_PROBE COMPLETE"]).join("\n")+"\n")
240.times { Graphics.update }
