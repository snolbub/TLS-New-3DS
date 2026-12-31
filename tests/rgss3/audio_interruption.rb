# Synthetic fixtures: musical effect (880 Hz) must pause BGM (440 Hz)
# and resume from its previous position, while BGS keeps progressing.
results=[]
def frames(n)
  values=[]
  n.times do
    Graphics.update
    Input.update
    values << yield
  end
  values
end
def near_held(values, before)
  values.all?{|p| (p-before).abs<0.12}
end
def resumed_at(values,before)
  first=values.find{|p| p>before+0.04}
  first && first<before+0.25 &&
    values.none?{|p| p>0 && p<before-0.12} &&
    values.last>before+0.25
end
begin
  Audio.bgm_play("Audio/BGM/tone.mp3",75,100,0.4)
  Audio.bgs_play("Audio/BGM/ambient.wav",30,100,0)
  start=frames(35){Audio.bgm_pos}.last
  ambient=Audio.bgs_pos
  Audio.me_play("Audio/BGM/me.wav",60,100)
  held=frames(20){Audio.bgm_pos}
  ambient_after=Audio.bgs_pos
  paused=start>0.4 && near_held(held,start)
  results << "TLS_ME_PAUSE #{paused ? 'PASS' : 'FAIL'} before=#{start.round(4)} min=#{held.min.round(4)} max=#{held.max.round(4)}"
  results << "TLS_ME_BGS #{ambient_after>ambient+0.1 ? 'PASS' : 'FAIL'} #{ambient.round(4)}->#{ambient_after.round(4)}"
  # ME is short; let it finish naturally, checking that BGM resumes rather
  # than restarting from the beginning or staying permanently paused.
  resumed=frames(90){Audio.bgm_pos}
  results << "TLS_ME_NATURAL_RESUME #{paused && resumed_at(resumed,start) ? 'PASS' : 'FAIL'} tail=#{resumed.last.round(4)}"
  Audio.bgm_play("Audio/BGM/tone.mp3",75,100,0.6)
  before=frames(25){Audio.bgm_pos}.last
  Audio.me_play("Audio/BGM/me.wav",60,100)
  held=frames(12){Audio.bgm_pos}
  Audio.me_stop
  resumed=frames(40){Audio.bgm_pos}
  results << "TLS_ME_STOP_RESUME #{near_held(held,before) && resumed_at(resumed,before) ? 'PASS' : 'FAIL'} before=#{before.round(4)} tail=#{resumed.last.round(4)}"
  Audio.me_play("Audio/BGM/me.wav",60,100)
  Audio.bgm_play("Audio/BGM/tone.mp3",75,100,1.2)
  new_held=frames(12){Audio.bgm_pos}
  Audio.me_fade(120)
  new_resumed=frames(50){Audio.bgm_pos}
  results << "TLS_ME_REPLACEMENT #{near_held(new_held,1.2) && resumed_at(new_resumed,1.2) ? 'PASS' : 'FAIL'} min=#{new_held.min.round(4)} max=#{new_held.max.round(4)} tail=#{new_resumed.last.round(4)}"
  Audio.me_play("Audio/BGM/me.wav",60,100)
  Audio.bgm_stop
  Audio.me_stop
  stopped=frames(25){Audio.bgm_pos}.all?{|p|p==0}
  results << "TLS_ME_NO_RESURRECT #{stopped ? 'PASS' : 'FAIL'}"
rescue Exception=>e
  results << "TLS_ME ERROR #{e.class}: #{e.message}"
ensure
  Audio.me_stop; Audio.bgm_stop; Audio.bgs_stop
end
File.write("sdmc:/rmxp3ds/test/audio-interruption.txt",(results+["TLS_ME COMPLETE"]).join("\n")+"\n")
120.times { Graphics.update }
