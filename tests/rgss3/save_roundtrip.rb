# Synthetic RGSS3 save roundtrip; never reads or writes a user's save.
result=[]
begin
  path="sdmc:/rmxp3ds/test/tls-generated-save.rvdata2"
  table=Table.new(4,3,2)
  4.times { |x| 3.times { |y| 2.times { |z| table[x,y,z]=x+4*y+12*z-12 } } }
  payload={:version=>1,:location=>[42,9],:inventory=>{"Potion"=>3},
           :table=>table,:color=>Color.new(23,45,67,89),:rect=>Rect.new(8,9,10,11)}
  File.open(path,"wb") { |f| Marshal.dump(payload,f) }
  restored=File.open(path,"rb") { |f| Marshal.load(f) }
  a=restored[:table]
  table_ok=a.xsize==4 && a.ysize==3 && a.zsize==2
  4.times { |x| 3.times { |y| 2.times { |z| table_ok &&= a[x,y,z]==table[x,y,z] } } }
  c=restored[:color]; r=restored[:rect]
  scalar_ok=restored[:version]==1 && restored[:location]==[42,9] &&
    restored[:inventory]=={"Potion"=>3} &&
    [c.red,c.green,c.blue,c.alpha]==[23,45,67,89] &&
    [r.x,r.y,r.width,r.height]==[8,9,10,11]
  result << "TLS_SAVE_TABLE #{table_ok ? 'PASS' : 'FAIL'}"
  result << "TLS_SAVE_DATA #{scalar_ok ? 'PASS' : 'FAIL'} bytes=#{File.size(path)}"
rescue Exception => e
  result << "TLS_SAVE ERROR #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/save-roundtrip.txt",(result+["TLS_SAVE COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
