# Synthetic 4-second tones only; tests the playback API, not game music.
results=[]
def samples(frames)
  positions=[]
  frames.times do
    Graphics.update
    Input.update
    positions << yield
  end
  positions
end
begin
  %w(wav ogg mp3).each do |ext|
    file="Audio/BGM/tone.#{ext}"
    Audio.bgm_play(file,80,100,3.45)
    positions=samples(105){Audio.bgm_pos}
    high=positions.index{|p| p>3.75}
    wrapped=high && positions[(high+1)..-1].any?{|p| p>0.15 && p<1.5}
    ok=high && wrapped && positions.all?{|p| p>=0 && p<=4.08}
    results << "TLS_LOOP_#{ext.upcase} #{ok ? 'PASS' : 'FAIL'} high=#{high.inspect} wrap=#{wrapped.inspect} zeros=#{positions.count(0)} max=#{positions.max.round(4)}"
    Audio.bgm_fade(400)
    faded=samples(65){Audio.bgm_pos}
    progressing=faded[0,8].any?{|p|p>0}
    ended=faded[-10,10].all?{|p|p==0}
    results << "TLS_FADE_#{ext.upcase} #{progressing && ended ? 'PASS' : 'FAIL'} first=#{faded[0,8].max.round(4)} tail=#{faded[-10,10].max.round(4)}"
    Audio.bgm_stop
  end
  # Pitch should change how far the source advances at the same frame count.
  deltas=[]
  [50,150].each do |pitch|
    Audio.bgm_play("Audio/BGM/tone.wav",80,pitch,0)
    positions=samples(75){Audio.bgm_pos}
    deltas << positions.max
    Audio.bgm_stop
  end
  ratio=deltas[0]>0 ? deltas[1]/deltas[0] : 0
  results << "TLS_PITCH #{ratio>2.0 && ratio<4.0 ? 'PASS' : 'FAIL'} slow=#{deltas[0].round(4)} fast=#{deltas[1].round(4)} ratio=#{ratio.round(3)}"
  Audio.bgs_play("Audio/BGM/tone.ogg",50,100,0)
  active=samples(35){Audio.bgs_pos}.any?{|p|p>0.15}
  Audio.bgs_fade(350)
  ending=samples(60){Audio.bgs_pos}
  results << "TLS_BGS_FADE #{active && ending[-10,10].all?{|p|p==0} ? 'PASS' : 'FAIL'} tail=#{ending[-10,10].max.round(4)}"
  # Exercise one-shot channels and their cleanup without user assets.
  Audio.me_play("Audio/BGM/tone.mp3",40,100)
  9.times { Audio.se_play("Audio/BGM/tone.wav",15,100) }
  samples(20){Audio.bgm_pos}
  Audio.me_stop
  Audio.se_stop
  Audio.bgs_stop
  Audio.bgm_play("Audio/BGM/tone.mp3",75,100,0)
  recovered=samples(40){Audio.bgm_pos}.max>0.2
  results << "TLS_RESTART_AUDIO #{recovered ? 'PASS' : 'FAIL'}"
rescue Exception=>e
  results << "TLS_LIFECYCLE ERROR #{e.class}: #{e.message}"
ensure
  Audio.bgm_stop
  Audio.bgs_stop
  Audio.me_stop
  Audio.se_stop
end
File.write("sdmc:/rmxp3ds/test/audio-lifecycle.txt",(results+["TLS_LIFECYCLE COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
