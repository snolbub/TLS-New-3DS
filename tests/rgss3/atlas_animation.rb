# Test real VX Ace animation phase changes, static A1, priority and alpha.
results=[]
begin
  Graphics.resize_screen(544,416)
  tilemap=Tilemap.new
  a1=Bitmap.new(512,384)
  water=[[235,25,25],[25,235,25],[25,25,235]]
  falls=[[230,210,30],[30,210,230],[210,30,230]]
  3.times do |i|
    a1.fill_rect(i*64,0,64,96,Color.new(*water[i]))
    a1.fill_rect(448,i*32,64,32,Color.new(*falls[i]))
  end
  still=[170,100,35]
  a1.fill_rect(192,0,64,192,Color.new(*still))
  a2=Bitmap.new(512,384); a2.fill_rect(0,0,512,384,Color.new(20,180,60))
  b=Bitmap.new(512,512); b.fill_rect(0,0,512,512,Color.new(230,200,40))
  d=Bitmap.new(512,512); d.fill_rect(0,0,512,512,Color.new(40,200,230))
  e=Bitmap.new(512,512); e.fill_rect(0,0,512,512,Color.new(220,20,60,128))
  tilemap.bitmaps[0]=a1
  tilemap.bitmaps[1]=a2
  tilemap.bitmaps[5]=b
  tilemap.bitmaps[7]=d
  tilemap.bitmaps[8]=e
  map=Table.new(17,13,4); flags=Table.new(8192)
  map[1,1,0]=2048
  map[2,1,0]=2048+5*48
  map[3,1,0]=2048+2*48
  map[5,1,2]=1; flags[1]=16
  map[6,1,2]=513
  map[7,1,0]=2816; map[7,1,2]=769
  tilemap.flags=flags; tilemap.map_data=map
  sprite_bitmap=Bitmap.new(64,32); sprite_bitmap.fill_rect(0,0,64,32,Color.new(250,25,25))
  sprite=Sprite.new; sprite.bitmap=sprite_bitmap; sprite.x=5*32; sprite.y=32; sprite.z=100
  close=lambda { |actual,expected| actual.zip(expected).all? { |a,b| (a-b).abs<16 } }
  sample=lambda { |snap,x| c=snap.get_pixel(x*32+16,48); [c.red,c.green,c.blue] }
  phases=[0,1,2,1]; waterfall=[0,1,2,0]
  4.times do |i|
    (i==0 ? 8 : 30).times { tilemap.update; Graphics.update }
    snap=Graphics.snap_to_bitmap
    w=sample.call(snap,1); f=sample.call(snap,2); s=sample.call(snap,3)
    ok=close.call(w,water[phases[i]]) && close.call(f,falls[waterfall[i]]) && close.call(s,still)
    results << "TLS_FRAME_PHASE_#{i} #{ok ? 'PASS' : 'FAIL'} water=#{w.inspect} falls=#{f.inspect} static=#{s.inspect}"
    if i==0
      high=sample.call(snap,5); low=sample.call(snap,6); blend=sample.call(snap,7)
      results << "TLS_PRIORITY_ABOVE #{close.call(high,[230,200,40]) ? 'PASS' : 'FAIL'} #{high.inspect}"
      results << "TLS_PRIORITY_BELOW #{close.call(low,[250,25,25]) ? 'PASS' : 'FAIL'} #{low.inspect}"
      results << "TLS_LAYER_ALPHA #{close.call(blend,[120,100,60]) ? 'PASS' : 'FAIL'} #{blend.inspect}"
    end
    snap.dispose
  end
rescue Exception=>e
  results << "TLS_FRAME ERROR #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/atlas-animation.txt",(results+["TLS_FRAME COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
