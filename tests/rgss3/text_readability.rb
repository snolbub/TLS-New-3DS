# Generic synthetic dialogue, not game text or artwork.
# Test real TrueType glyphs at the VX Ace logical resolution and profile scale.
results=[]
begin
  Graphics.resize_screen(544,416)
  view=Sprite.new
  panel=Bitmap.new(544,416)
  panel.fill_rect(0,0,544,416,Color.new(20,25,42,255))
  panel.fill_rect(20,210,504,176,Color.new(38,48,72,255))
  panel.font.name="DejaVu Sans"
  panel.font.color=Color.new(245,245,245,255)
  panel.font.outline=false
  panel.font.shadow=false
  panel.font.size=24
  panel.draw_text(40,35,460,48,"Runtime display test",0)
  panel.font.size=22
  panel.draw_text(40,230,464,35,"Choose an option:",0)
  panel.draw_text(40,270,464,35,"Continue   Save   Exit",0)
  panel.font.size=18
  panel.draw_text(40,326,464,35,"0123456789  ABC abc",0)
  view.bitmap=panel
  12.times { Graphics.update; Input.update }
  snap=Graphics.snap_to_bitmap
  results << "TLS_TEXT_SIZE logical=#{Graphics.width}x#{Graphics.height} snapshot=#{snap.width}x#{snap.height}"
  results << "TLS_TEXT_FONT #{Font.exist?('DejaVu Sans') ? 'PASS' : 'FAIL'}"
  # Collect the actual light glyph pixel bounding box and coverage, excluding
  # the dark panels. Coordinates are transformed for any scaled snapshot.
  [[35,83,"TITLE"],[230,265,"PROMPT"],[270,305,"MENU"],[326,361,"SMALL"]].each do |y0,y1,label|
    x0=(40*snap.width/544.0).floor
    x1=(504*snap.width/544.0).ceil
    top=(y0*snap.height/416.0).floor
    bottom=(y1*snap.height/416.0).ceil
    points=[]
    (top...bottom).each do |y|
      (x0...x1).each do |x|
        c=snap.get_pixel(x,y)
        points << [x,y] if c.red>140 && c.green>140 && c.blue>140
      end
    end
    w=points.empty? ? 0 : points.map{|p|p[0]}.max-points.map{|p|p[0]}.min+1
    h=points.empty? ? 0 : points.map{|p|p[1]}.max-points.map{|p|p[1]}.min+1
    ok=points.size>25 && w>=20 && h>=6 && h<bottom-top
    results << "TLS_TEXT_#{label} #{ok ? 'PASS' : 'FAIL'} pixels=#{points.size} bounds=#{w}x#{h}"
  end
rescue Exception=>e
  results << "TLS_TEXT ERROR #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/text-readability.txt",(results+["TLS_TEXT COMPLETE"]).join("\n")+"\n")
240.times { Graphics.update }
