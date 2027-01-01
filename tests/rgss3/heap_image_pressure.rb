# Synthetic ordinary heap pressure and native image decode, no original files.
# Retained strings represent live Ruby data; each phase validates a real
# indexed-PNG load under pressure, then releases the texture.
results=[]
live=[]
out="sdmc:/rmxp3ds/test/image-heap.txt"
write=lambda { File.write(out,results.join("\n")+"\n") }
begin
  [0,16,24,32,36,40,44,48,52].each do |target|
    begin
      while live.size < target
        live << ("x" * (1024*1024))
      end
      GC.start
      b=Bitmap.new("Graphics/fixture.png")
      pixel=b.get_pixel(5,5)
      ok=b.width==384 && b.height==960 && pixel.red>190 && pixel.green<40 && pixel.blue<40
      results << "HEAP_IMAGE #{target} MiB #{ok ? 'PASS' : 'FAIL_PIXEL'}"
      b.dispose
      b=nil
      Graphics.update
    rescue Exception=>e
      results << "HEAP_IMAGE #{target} MiB FAIL #{e.class}: #{e.message.to_s[0,180]}"
      live.clear
      GC.start
      break
    ensure
      b.dispose if b && !b.disposed?
      write.call
    end
  end
ensure
  live.clear
  GC.start
  results << "HEAP_IMAGE COMPLETE"
  write.call
end
120.times { Graphics.update }
