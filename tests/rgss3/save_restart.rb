# Second emulator launch: confirm the file written by save_roundtrip.rb
# persists and loads correctly after runtime shutdown.
result=[]
begin
  path="sdmc:/rmxp3ds/test/tls-generated-save.rvdata2"
  restored=File.open(path,"rb") { |f| Marshal.load(f) }
  a=restored[:table]
  ok=a.xsize==4 && a.ysize==3 && a.zsize==2
  4.times { |x| 3.times { |y| 2.times { |z| ok &&= a[x,y,z]==x+4*y+12*z-12 } } }
  c=restored[:color]; r=restored[:rect]
  ok &&= restored[:location]==[42,9] && restored[:version]==1 &&
    restored[:inventory]=={"Potion"=>3} &&
    [c.red,c.green,c.blue,c.alpha]==[23,45,67,89] &&
    [r.x,r.y,r.width,r.height]==[8,9,10,11]
  result << "TLS_SAVE_RESTART #{ok ? 'PASS' : 'FAIL'} bytes=#{File.size(path)}"
rescue Exception => e
  result << "TLS_SAVE_RESTART FAIL #{e.class}: #{e.message}"
end
File.write("sdmc:/rmxp3ds/test/save-restart.txt",(result+["TLS_RESTART COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
