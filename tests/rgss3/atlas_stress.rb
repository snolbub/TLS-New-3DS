# Repeated synthetic VX Ace map loads, scrolling and disposal while music runs.
# Guest clock/object counts are diagnostics, not physical console benchmarks.
results=[]
preview=preview_sprite=nil
maps=24
frames_per_map=50
clock=lambda { Process.clock_gettime(Process::CLOCK_MONOTONIC) rescue Time.now.to_f }
near=lambda { |a,b| a.zip(b).all?{|v,e|(v-e).abs<16} }
pixel=lambda { |snap,x,y| c=snap.get_pixel(x,y); [c.red,c.green,c.blue] }
begin
  Graphics.resize_screen(544,416)
  GC.start
  before=GC.stat[:heap_live_slots] rescue nil
  start=clock.call
  first_frame=Graphics.frame_count
  failures=0
  audio_samples=[]
  Audio.bgm_play("Audio/BGM/tone.mp3",70,100,0)
  maps.times do |i|
    view=tilemap=ground=b=e=snap=nil
    begin
      view=Viewport.new(0,0,544,416)
      tilemap=Tilemap.new(view)
      base=i.even? ? [25,190,60] : [40,65,210]
      overlay=i.even? ? [225,160,30] : [210,45,135]
      extra=i.even? ? [40,180,225] : [230,210,45]
      ground=Bitmap.new(512,384); ground.fill_rect(0,0,512,384,Color.new(*base))
      b=Bitmap.new(512,512); b.fill_rect(0,0,512,512,Color.new(*overlay))
      e=Bitmap.new(512,512); e.fill_rect(0,0,512,512,Color.new(*extra))
      tilemap.bitmaps[1]=ground; tilemap.bitmaps[5]=b; tilemap.bitmaps[8]=e
      data=Table.new(28,20,4)
      28.times {|x|20.times {|y|data[x,y,0]=2816}}
      data[4,3,2]=1; data[6,3,2]=769
      tilemap.flags=Table.new(8192)
      tilemap.map_data=data
      frames_per_map.times do |f|
        tilemap.ox=32+(f%32)
        tilemap.oy=16+(f%16)
        tilemap.update
        Graphics.update
        Input.update
      end
      ox=tilemap.ox; oy=tilemap.oy
      snap=Graphics.snap_to_bitmap
      p0=pixel.call(snap,3*32+16-ox,3*32+16-oy)
      p1=pixel.call(snap,4*32+16-ox,3*32+16-oy)
      p2=pixel.call(snap,6*32+16-ox,3*32+16-oy)
      ok=near.call(p0,base) && near.call(p1,overlay) && near.call(p2,extra)
      failures+=1 unless ok
      results << "TLS_MAP_CYCLE #{i} #{ok ? 'PASS' : 'FAIL'} #{p0.inspect} #{p1.inspect} #{p2.inspect}"
      audio_samples << Audio.bgm_pos
      # Keep the actual final framebuffer for the cloud screenshot after
      # disposing the map. The earlier pixel checks remain unchanged.
      if i==maps-1
        preview=snap; snap=nil
      end
    ensure
      [snap,tilemap,ground,b,e,view].compact.each {|obj| obj.dispose unless obj.disposed?}
    end
  end
  frames=Graphics.frame_count-first_frame
  elapsed=clock.call-start
  GC.start
  after=GC.stat[:heap_live_slots] rescue nil
  results << "TLS_STRESS_MAPS #{failures==0 ? 'PASS' : 'FAIL'} cycles=#{maps} failed=#{failures}"
  present=audio_samples.count{|p|p>0}
  changes=audio_samples.each_cons(2).count{|a,b|(a-b).abs>0.05}
  results << "TLS_STRESS_AUDIO #{present>=maps-2 && changes>=maps-3 ? 'PASS' : 'FAIL'} active=#{present}/#{maps} advancing=#{changes}"
  results << "TLS_STRESS_METRICS frames=#{frames} guest_seconds=#{elapsed.round(3)} guest_fps=#{elapsed>0 ? (frames/elapsed).round(2) : 'unknown'} ruby_live_before=#{before} ruby_live_after=#{after}"
rescue Exception=>e
  results << "TLS_STRESS ERROR #{e.class}: #{e.message}"
ensure
  Audio.bgm_stop
end
if preview
  preview_sprite=Sprite.new; preview_sprite.bitmap=preview
  4.times { Graphics.update }
end
File.write("sdmc:/rmxp3ds/test/atlas-stress.txt",(results+["TLS_STRESS COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
preview_sprite.dispose if preview_sprite
preview.dispose if preview
