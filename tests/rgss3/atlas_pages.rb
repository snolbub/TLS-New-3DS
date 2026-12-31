# Demonstrate four independent 1024x512 textures, not the patched native renderer.
results=[]
begin
  Graphics.resize_screen(544,416)
  colors=[Color.new(255,20,20,255),Color.new(20,220,45,255),Color.new(25,40,240,255),Color.new(240,220,30,255)]
  pages=colors.map do |color|
    page=Bitmap.new(1024,512)
    src=Bitmap.new(32,32)
    src.fill_rect(0,0,32,32,color)
    page.blt(512,256,src,Rect.new(0,0,32,32))
    src.dispose
    page
  end
  sprites=pages.each_with_index.map do |page,index|
    sprite=Sprite.new
    sprite.bitmap=page
    sprite.src_rect.set(512,256,32,32)
    sprite.x=32+index*64
    sprite.y=32
    sprite.zoom_x=2
    sprite.zoom_y=2
    sprite
  end
  8.times { Graphics.update }
  snap=Graphics.snap_to_bitmap
  [[40,40],[104,40],[168,40],[232,40]].each_with_index do |xy,i|
    c=snap.get_pixel(*xy)
    ok=case i
    when 0 then c.red>190 && c.green<90
    when 1 then c.green>170 && c.red<90
    when 2 then c.blue>190 && c.red<90
    when 3 then c.red>190 && c.green>170 && c.blue<90
    end
    results << "TLS_PAGE_#{i} #{ok ? 'PASS' : 'FAIL'} #{[c.red,c.green,c.blue].inspect}"
  end
  snap.dispose
  # Keep both pages visible for the screenshot.
rescue Exception => e
  results << "TLS_PAGES ERROR #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/atlas-pages.txt",(results+["TLS_PAGES COMPLETE"]).join("\n")+"\n")
600.times { Graphics.update }
