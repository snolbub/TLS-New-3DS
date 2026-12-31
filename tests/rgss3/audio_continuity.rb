# Synthetic tones only: sustain each format through a loop boundary so an
# independent PCM capture can distinguish WAV/OGG/MP3 by playback pitch.
results=[]
begin
  [["wav",100],["ogg",150],["mp3",50]].each do |ext,pitch|
    Audio.bgm_play("Audio/BGM/tone.#{ext}",80,pitch,3.45)
    positions=[]
    300.times do
      Graphics.update
      Input.update
      positions << Audio.bgm_pos
    end
    high=positions.index{|p| p>3.75}
    wrapped=high && positions[(high+1)..-1].any?{|p| p>0.15 && p<1.5}
    advancing=positions.each_cons(2).count{|a,b|b>a}
    ok=high && wrapped && positions.all?{|p|p>=0 && p<=4.08} && advancing>100
    results << "TLS_CONTINUITY_#{ext.upcase} #{ok ? 'PASS' : 'FAIL'} high=#{high.inspect} wrap=#{wrapped.inspect} advances=#{advancing} zeros=#{positions.count(0)}"
    Audio.bgm_stop
    25.times { Graphics.update; Input.update }
  end
rescue Exception=>e
  results << "TLS_CONTINUITY ERROR #{e.class}: #{e.message}"
ensure
  Audio.bgm_stop
end
File.write("sdmc:/rmxp3ds/test/audio-continuity.txt",(results+["TLS_CONTINUITY COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
