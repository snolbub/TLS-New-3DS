# Synthetic mixed VX Ace map: all nine tileset sheets, overlay, shadow.
results=[]
begin
  Graphics.resize_screen(544,416)
  sheets=[
    ["A1",2048,512,384,[238,40,40]],["A2",2816,512,384,[25,215,50]],
    ["A3",4352,512,256,[35,60,234]],["A4",5888,512,480,[228,215,35]],
    ["A5",1536,256,512,[220,40,215]],["B",1,512,512,[40,220,220]],
    ["C",257,512,512,[220,110,30]],["D",513,512,512,[180,90,245]],
    ["E",769,512,512,[225,225,225]]
  ]
  tilemap=Tilemap.new
  bitmaps=[]
  data=Table.new(17,13,4)
  flags=Table.new(8192)
  sheets.each_with_index do |sheet,i|
    label,id,w,h,rgb=sheet
    bm=Bitmap.new(w,h); bm.fill_rect(0,0,w,h,Color.new(*rgb))
    bitmaps << bm
    tilemap.bitmaps[i]=bm
    data[1+(i%3),1+(i/3),0]=id
  end
  # Ground A2 plus opaque D, then A2 ground plus native shadow.
  data[5,1,0]=2816
  data[5,1,2]=513
  data[6,1,0]=2816
  data[6,1,3]=15
  tilemap.flags=flags
  tilemap.map_data=data
  8.times {tilemap.update; Graphics.update}
  snap=Graphics.snap_to_bitmap
  sample=lambda { |x,y| c=snap.get_pixel(x*32+16,y*32+16);[c.red,c.green,c.blue] }
  close=lambda { |rgb,expected| rgb.zip(expected).all? { |a,b| (a-b).abs<16 } }
  sheets.each_with_index do |sheet,i|
    actual=sample.call(1+i%3,1+i/3)
    results << "TLS_MIXED_#{sheet[0]} #{close.call(actual,sheet[4]) ? 'PASS' : 'FAIL'} #{actual.inspect}"
  end
  overlay=sample.call(5,1)
  results << "TLS_MIXED_OVERLAY #{close.call(overlay,sheets[7][4]) ? 'PASS' : 'FAIL'} #{overlay.inspect}"
  shadow=sample.call(6,1)
  results << "TLS_MIXED_SHADOW #{shadow[1]>20 && shadow[1]<200 && shadow[1]>shadow[0]*2 ? 'PASS' : 'FAIL'} #{shadow.inspect}"
  snap.dispose
  # Keep the map live for an additional animation cycle; A1 stays colored.
  70.times {tilemap.update;Graphics.update}
  snap=Graphics.snap_to_bitmap
  animated=sample.call(1,1)
  results << "TLS_MIXED_ANIMATION #{close.call(animated,sheets[0][4]) ? 'PASS' : 'FAIL'} #{animated.inspect}"
  snap.dispose
rescue Exception=>e
  results << "TLS_MIXED ERROR #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/atlas-extended.txt",(results+["TLS_MIXED COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
