# Synthetic sustained-overload regression; no external assets.
results = []
begin
  Graphics.resize_screen(544,416)
  Graphics.frame_rate = 60
  sprite = Sprite.new
  sprite.bitmap = Bitmap.new(64,64)
  sprite.bitmap.fill_rect(0,0,64,64,Color.new(230,60,35))
  12.times { Graphics.update }
  # A CPU-heavy map loop can be slower than the requested target FPS even
  # if every render is skipped. Require native forced-present log separately.
  60.times do |i|
    start = Time.now
    while Time.now - start < 0.045
      # Intentionally consume a bounded amount of guest time.
    end
    sprite.x = (i % 4) * 8
    Graphics.update
  end
  sprite.x = 0
  12.times { Graphics.update }
  shot = Graphics.snap_to_bitmap
  color = shot.get_pixel(16,16)
  shot.dispose
  ok = [color.red,color.green,color.blue].zip([230,60,35]).all? { |a,b| (a-b).abs < 16 }
  results << "TLS_FRAME_STARVATION PIXELS #{ok ? 'PASS' : 'FAIL'}"
  sprite.bitmap.dispose
  sprite.dispose
rescue Exception => e
  results << "TLS_FRAME_STARVATION ERROR #{e.class}"
end
File.write("sdmc:/rmxp3ds/test/frame-starvation.txt",(results+["TLS_FRAME_STARVATION COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
