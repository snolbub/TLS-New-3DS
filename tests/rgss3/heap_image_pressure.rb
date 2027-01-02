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
  # Keep the highest-pressure ordinary heap data alive while exercising a
  # large source atlas well beyond a single 3DS texture. The second load
  # detects a retained-backing leak rather than relying on one successful blit.
  if live.size==max_mib
    2.times do |i|
      mega=dest=nil
      begin
        mega=Bitmap.new("Graphics/mega-fixture.png")
        top=mega.get_pixel(5,5)
        low=mega.get_pixel(5,12286)
        opaque=mega.get_pixel(6,12286)
        ok=mega.width==400 && mega.height==12288
        ok &&= [top.red,top.green,top.blue,top.alpha]==[220,20,20,255]
        ok &&= [low.red,low.green,low.blue,low.alpha]==[17,123,201,96]
        ok &&= [opaque.red,opaque.green,opaque.blue,opaque.alpha]==[190,70,15,255]
        dest=Bitmap.new(8,8)
        dest.blt(1,1,mega,Rect.new(6,12286,1,1))
        sample=dest.get_pixel(1,1)
        ok &&= [sample.red,sample.green,sample.blue,sample.alpha]==[190,70,15,255]
        mega.set_pixel(6,12286,Color.new(24,160,75,255))
        changed=mega.get_pixel(6,12286)
        ok &&= [changed.red,changed.green,changed.blue,changed.alpha]==[24,160,75,255]
        results << "MEGA_IMAGE #{i} #{ok ? 'PASS' : 'FAIL_PIXEL'}"
      rescue Exception=>e
        results << "MEGA_IMAGE #{i} FAIL #{e.class}: #{e.message.to_s[0,180]}"
      ensure
        dest.dispose if dest && !dest.disposed?
        mega.dispose if mega && !mega.disposed?
        write.call
      end
      Graphics.update
    end
  end
ensure
  live.clear
  GC.start
  results << "HEAP_IMAGE COMPLETE"
  write.call
end
120.times { Graphics.update }
