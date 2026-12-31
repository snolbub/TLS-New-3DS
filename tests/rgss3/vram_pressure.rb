# Synthetic render-target cache pressure. No game resources.
# RGSS3 base resolution and message-sized surfaces intentionally cross
# a PICA power-of-two boundary; each blt requires actual target rendering.
results=[]
source=nil
live=[]
assets=[]
begin
  Graphics.resize_screen(544,416)
  source=Bitmap.new(64,64)
  source.fill_rect(0,0,64,64,Color.new(45,190,95))
  src_rect=Rect.new(0,0,64,64)
  near=lambda { |c| (c.red-45).abs<16 && (c.green-190).abs<16 && (c.blue-95).abs<16 }
  # Retain generated (CPU-filled) asset-sized textures alongside render
  # targets: 24 MiB of RGBA8, representing active graphics cache pressure.
  24.times do
    asset=Bitmap.new(512,512)
    asset.fill_rect(0,0,512,512,Color.new(75,80,185))
    assets<<asset
  end
  # Keep six distinct scene-size render targets alive while recycling
  # disposed temporary bitmaps. This is a bounded synthetic workload.
  6.times do |i|
    b=Bitmap.new(544,416-i*8)
    live<<b
    b.blt(8,8,source,src_rect)
  end
  12.times do |i|
    b=Bitmap.new(544-i*2,416-i*3)
    b.blt(8,8,source,src_rect)
    b.dispose
    temp=Bitmap.new(520,96+i*2)
    temp.blt(8,8,source,src_rect)
    temp.dispose
    Graphics.update
  end
  asset_color=assets.last.get_pixel(32,32)
  results << "TLS_VRAM_ASSET #{(asset_color.blue-185).abs<16 ? 'PASS' : 'FAIL'}"
  # Existing live targets must survive the eviction path with correct pixels.
  live.each_with_index do |b,i|
    c=b.get_pixel(32,32)
    results << "TLS_VRAM_LIVE_#{i} #{near.call(c) ? 'PASS' : 'FAIL'} #{[c.red,c.green,c.blue].inspect}"
  end
  # World is intentionally dark; a message-sized independent window must
  # appear above it. Verify actual framebuffer, not merely an API success.
  fade=Viewport.new(0,0,544,416)
  fade.color=Color.new(0,0,0,255)
  fade.z=100
  window=Window.new(0,280,544,120)
  window.z=200
  window.opacity=0
  window.contents=Bitmap.new(520,96)
  window.contents.blt(16,16,source,src_rect)
  12.times { window.update; Graphics.update }
  snap=Graphics.snap_to_bitmap
  c=snap.get_pixel(44,324)
  results << "TLS_VRAM_DIALOGUE #{near.call(c) ? 'PASS' : 'FAIL'} #{[c.red,c.green,c.blue].inspect}"
  dark=snap.get_pixel(100,100)
  results << "TLS_VRAM_DARK_WORLD #{[dark.red,dark.green,dark.blue].all?{|v|v<16} ? 'PASS' : 'FAIL'}"
  snap.dispose
rescue Exception=>e
  results << "TLS_VRAM ERROR #{e.class}: #{e.message}"
ensure
  (live+assets).each {|b| b.dispose unless b.disposed?}
  source.dispose if source && !source.disposed?
end
File.write("sdmc:/rmxp3ds/test/vram-pressure.txt",(results+["TLS_VRAM COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
