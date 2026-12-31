# Synthetic graphics diagnostics; no game artwork is used.
results = []
log = ->(key, success, detail) { results << "TLS_#{key} #{success ? 'PASS' : 'FAIL'} #{detail}" }
def sample
  8.times { Graphics.update }
  bmp = Graphics.snap_to_bitmap
  # Snap coordinates are logical; use center to avoid border scaling.
  c = bmp.get_pixel(40, 40)
  bmp.dispose
  [c.red, c.green, c.blue]
end
def red?(rgb)
  rgb[0] > 190 && rgb[1] < 90
end
begin
  Graphics.resize_screen(544,416)
  tex = Bitmap.new(512,512)
  tex.fill_rect(0,0,512,512,Color.new(255,20,20,255))
  c=tex.get_pixel(40,40)
  log.call('BITMAP',red?([c.red,c.green,c.blue]), [c.red,c.green,c.blue].inspect)
  sprite=Sprite.new
  sprite.bitmap=tex
  pixel=sample
  log.call('SPRITE',red?(pixel),pixel.inspect)
  sprite.dispose
  [[5,1,'B'],[7,513,'D'],[4,1536,'A5']].each do |index,id,label|
    tilemap=Tilemap.new
    tilemap.bitmaps[index]=tex
    data=Table.new(17,13,4)
    17.times { |x| 13.times { |y| data[x,y,0]=id } }
    tilemap.flags=Table.new(8192)
    tilemap.map_data=data
    pixel=sample
    log.call("TILE_#{label}",red?(pixel),pixel.inspect)
    tilemap.dispose
  end
  tex.dispose
rescue Exception => e
  results << "TLS_DIAGNOSTIC ERROR #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/diagnostic.txt",(results+["TLS_DIAGNOSTIC COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
