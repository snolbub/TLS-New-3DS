# Synthetic ordinary heap pressure and native image decode, no original files.
# Retained strings represent live Ruby data; each phase validates a real
# indexed-PNG load under pressure, then releases the texture.
results=[]
live=[]
out="sdmc:/rmxp3ds/test/image-heap.txt"
write=lambda { File.write(out,results.join("\n")+"\n") }
begin
  max_mib=52 # PROBE_MAX_MIB
  ([0,16,24,32,36,40,44,48,52]+(53..max_mib).to_a).each do |target|
    begin
      while live.size < target
        live << ("x" * (1024*1024))
      end
      GC.start
      b=Bitmap.new("Graphics/fixture.png")
      pixel=b.get_pixel(5,5)
      ok=b.width==384 && b.height==960 && pixel.red==220 && pixel.green==20 && pixel.blue==20 && pixel.alpha==255
      alpha_pixel=b.get_pixel(7,5)
      ok &&= alpha_pixel.red==17 && alpha_pixel.green==123 && alpha_pixel.blue==201 && alpha_pixel.alpha==96
      # Verify the highest-pressure readback also sees a changed coordinate,
      # without modifying the source file or allocating a full CPU surface.
      if target>=52
        b.set_pixel(5,5,Color.new(25,170,90,255))
        changed=b.get_pixel(5,5)
        neighbor=b.get_pixel(6,5)
        ok &&= changed.red==25 && changed.green==170 && changed.blue==90 && changed.alpha==255 && neighbor.red==220 && neighbor.green==20 && neighbor.blue==20
      end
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
