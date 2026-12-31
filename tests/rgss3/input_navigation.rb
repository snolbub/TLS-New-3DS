# Generic input probe. The host sends one key at a time on an isolated display.
# Optional v10 prelude is injected by the host; no game data is needed.
keys=[:DOWN,:LEFT,:RIGHT,:UP,:A,:B,:C,:X,:Y,:Z,:L,:R]
root="sdmc:/rmxp3ds/test/"
File.open(root+"input-events.txt","w") do |log|
  previous=[]
  450.times do |i|
    Graphics.update
    Input.update
    pressed=keys.select{|k| Input.press?(k)}
    triggered=keys.select{|k| Input.trigger?(k)}
    repeated=keys.select{|k| Input.repeat?(k)}
    if pressed!=previous || !triggered.empty? || !repeated.empty?
      log.puts("#{i} press=#{pressed.join(',')} trigger=#{triggered.join(',')} repeat=#{repeated.join(',')} dir4=#{Input.dir4}")
      log.flush
    end
    if defined?(ThreeDSPlayability)
      [:DOWN,:LEFT,:RIGHT,:UP].each do |d|
        ThreeDSPlayability.cursor do
          first=Input.repeat?(d)
          second=Input.repeat?(d)
          log.puts("CURSOR FAIL #{i} #{d}") if second || first!=repeated.include?(d)
        end
      end
    end
    previous=pressed
    if i%2==0
      log.puts("F #{i}")
      log.flush
    end
  end
  log.puts("COMPLETE")
end
