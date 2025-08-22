STDOUT.sync = true
trap("INT"){ print "\e[?25h\e[0m\n"; exit }
print "\e[2J\e[?25l"

w = (ENV["COLUMNS"] || 80).to_i.clamp(40, 160)
h = (ENV["LINES"] || 28).to_i.clamp(20, 60)
seed = Random.new(rand(1<<31))
t0 = Time.now

def c(r,g,b) = "\e[38;2;#{r};#{g};#{b}m"
def b(r,g,b) = "\e[48;2;#{r};#{g};#{b}m"
def at(x,y) = "\e[#{y};#{x}H"
def clr = "\e[0m"
def f(a,b,t) = a + (b-a)*t
def ease(x) = x*x*(3-2*x)
def hash(n) = Math.sin(n*12.9898)*43758.5453 % 1
def n2(x,y) = (hash(x*127.1+y*311.7)*2-1) + (hash(x*269.5+y*183.3)*2-1)/2
def noise(x,y)
  iX, iY = x.floor, y.floor
  fX, fY = x-iX, y-iY
  v00 = n2(iX,   iY)
  v10 = n2(iX+1, iY)
  v01 = n2(iX,   iY+1)
  v11 = n2(iX+1, iY+1)
  i1 = f(v00, v10, ease(fX))
  i2 = f(v01, v11, ease(fX))
  f(i1, i2, ease(fY))
end

grid = Array.new(h){ Array.new(w," ") }
sea = Array.new(w){ 0.0 }
wind = 0.0
surge = 0.0
quake = 0.0
embers = []
ashes = []
fade = ->(x){ [[x-0.02,0].max,1].min }

def palette_dark(t)
  r = (20 + 60*Math.sin(t*0.7 + 0)).to_i.clamp(0,255)
  g = (15 + 40*Math.sin(t*0.7 + 2)).to_i.clamp(0,255)
  b = (30 + 90*Math.sin(t*0.7 + 4)).to_i.clamp(0,255)
  [r,g,b]
end

def storm_char(v, q)
  return "≈" if v > 0.45
  return "~" if v > 0.25
  return "░" if q > 0.5
  return "·"
end

def quake_char(q)
  return "█" if q > 0.85
  return "▓" if q > 0.65
  return "▒" if q > 0.45
  return "░" if q > 0.25
  " "
end

def lightning(x,y,w,h)
  nodes = [[x,y]]
  6.times do
    lx, ly = nodes[-1]
    nx = (lx + [-1,0,1,2].sample).clamp(2, w-2)
    ny = (ly + [1,1,2].sample).clamp(2, h-2)
    nodes << [nx,ny]
  end
  nodes
end

def banner(text,w)
  pad = [0,(w - text.size)/2].max
  " " * pad + text
end

def tone(s)
  s.chars.map.with_index{ |ch,i|
    base = 140 + (i%3)*20
    "\e[38;2;#{base};#{base/2};#{base/3}m#{ch}"
  }.join + "\e[0m"
end

def glyphs
  %w[.,`'·:;⋱⋰*+oO0#%@]
end

phase = 0
ticks = 0
name = ["S", "I", "L", "E", "N", "C", "E"]
title = "CATACLYSM: a terminal liturgy"
doom_clock = 0.0

loop do
  t = Time.now - t0
  doom_clock = [0.0, [1.0, t/33.0].min].clamp(0.0,1.0)
  wind = Math.sin(t*0.8) * 0.7 + noise(t*0.2, 0)*0.3
  surge = ease(doom_clock) * 0.6 + [0, noise(0, t*0.3)].max*0.2
  quake = (noise(t*0.4, t*0.6).abs) ** 3

  h.times do |y|
    w.times do |x|
      v = noise(x*0.08 + wind*2, y*0.05 + t*0.2)
      q = noise(x*0.15 + t*0.8, y*0.15 - t*0.7).abs
      sea[x] = f(sea[x], surge*(0.4 + noise(x*0.03, t*0.1)*0.6), 0.05)
      hl = (h*0.45 + noise(x*0.03, 0)*5).to_i
      wl = (h* (0.55 + sea[x])).to_i
      ch = " "
      if y > wl
        ch = " "
      elsif y > hl
        ch = storm_char(v, q)
      else
        ch = quake_char(q + (0.2*noise(x*0.3, y*0.3 + t*0.5)).abs)
      end
      grid[y][x] = ch
    end
  end

  if seed.rand < 0.12 + quake*0.2
    lx = seed.rand(3..w-3)
    path = lightning(lx, 2, w, h/2)
    path.each{ |(px,py)| grid[py][px] = "╎" }
    embers << {x: lx, y: h/2 + seed.rand(0..3), life: 1.0}
  end

  embers.each do |e|
    e[:y] += seed.rand * 0.7 + 0.2
    e[:x] += (seed.rand - 0.5) * 0.8 + wind*0.2
    e[:life] = fade[e[:life]]
    ashes << {x: e[:x], y: e[:y], life: e[:life]*0.5} if seed.rand < 0.3
  end
  embers.select!{ |e| e[:life] > 0.05 && e[:y] < h-2 && e[:x] > 1 && e[:x] < w-1 }

  ashes.each do |a|
    a[:y] += 0.5 + surge*0.3
    a[:x] += wind*0.4 + (seed.rand-0.5)*0.2
    a[:life] = fade[a[:life]]
  end
  ashes.select!{ |a| a[:life] > 0.03 && a[:y] < h-1 && a[:x] > 1 && a[:x] < w-1 }

  r,g,b = palette_dark(t)
  print at(1,1) + b(0,0,0) + c(r,g,b) + banner(title, w).ljust(w) + clr

  (2..h-2).each do |yy|
    print at(1, yy)
    line = grid[yy].join
    print line
  end

  embers.each do |e|
    ex = e[:x].to_i.clamp(2, w-2)
    ey = e[:y].to_i.clamp(2, h-2)
    intensity = (e[:life]*255).to_i.clamp(60,255)
    print at(ex, ey) + c(intensity, (intensity*0.5).to_i, 30) + "•" + clr
  end

  ashes.each do |a|
    ax = a[:x].to_i.clamp(2, w-2)
    ay = a[:y].to_i.clamp(2, h-2)
    shade = (a[:life]*180).to_i
    print at(ax, ay) + c(shade/2, shade/2, shade/2) + glyphs.sample + clr
  end

  meter_w = (w*0.6).to_i
  filled = (meter_w * doom_clock).to_i
  print at(2, h-1) + c(180,180,180) + "OMEN ".ljust(6) + clr
  print c(90,90,90) + "[" + clr
  print c(180,20,20) + "■"*filled + clr + c(60,60,60) + "·"*(meter_w-filled) + clr
  print c(90,90,90) + "]" + clr
  print c(120,120,120) + "  #{(doom_clock*100).to_i}%".rjust(5) + clr

  if ticks % 20 == 0
    s = [
      "the sky learns new alphabets of ruin",
      "rivers swallow their names and keep moving",
      "wind rehearses elegies against broken steel",
      "the ground remembers every footstep and shakes them loose",
      "sirens bloom like iron flowers, late and loud",
      "some doors survive by forgetting who they were",
      "tomorrow arrives barefoot, carrying salt"
    ].sample
    print at(2, h) + " " * (w-2)
    print at(2, h) + tone(s)[0,w-2]
  end

  phase += 1
  ticks += 1

  break if doom_clock >= 1.0 && ticks > 120
  sleep 0.04
end

print at(1, h/2) + c(230,230,230) + b(0,0,0)
final = [
  "We are the quiet after thunder, counting the teeth it took.",
  "Not survived—repurposed, like glass remade into edges.",
  "Where the map burned, we learned to read the ash.",
  "The ocean kept our secrets and returned the keys."
].sample
line = banner(final, w)[0,w]
print line + clr
print at(1,h) + "\e[?25h\n"
