.pragma library
// Everything the buddy says, in English and Brazilian Portuguese.
// Short lines: they live in a speech bubble.

var STRETCHES = [
  { frame: "neck",  en: ["Neck tilt", "Ear to shoulder, slow. 15 s each side."],
                    pt: ["Pescoço de lado", "Orelha no ombro, devagar. 15 s cada lado."] },
  { frame: "reach", en: ["Reach for the sky", "Lace your fingers, push your palms up. Breathe 3 times."],
                    pt: ["Alcance o céu", "Entrelace os dedos e empurre as mãos pra cima. Respire 3 vezes."] },
  { frame: "neck",  en: ["Shoulder rolls", "Roll your shoulders back 10 times. Then forward."],
                    pt: ["Ombros em círculo", "Gire os ombros pra trás 10 vezes. Depois pra frente."] },
  { frame: "reach", en: ["Wrist rescue", "Arm out, gently pull your fingers back. 15 s each hand."],
                    pt: ["Salva-punho", "Braço esticado, puxe os dedos pra trás com calma. 15 s cada mão."] },
  { frame: "neck",  en: ["Chin tuck", "Pull your chin straight back, double-chin style. Hold 5 s, 5 times."],
                    pt: ["Queixo pra trás", "Leve o queixo pra trás, papada mesmo. Segure 5 s, 5 vezes."] },
  { frame: "reach", en: ["Seated twist", "Turn your chest to one side, hold the chair. 15 s each way."],
                    pt: ["Torção sentada", "Gire o tronco pro lado segurando a cadeira. 15 s cada lado."] },
  { frame: "reach", en: ["Chest opener", "Hands behind your back, squeeze the shoulder blades. 20 s."],
                    pt: ["Abre o peito", "Mãos atrás das costas, junte as escápulas. 20 s."] }
]

var CALL = {
  water: {
    en: ["Water break! A few sips, please.", "Glug glug time. Grab your water.", "Your brain is 75% water. Top it up!", "Hydration check: when did you last drink?"],
    pt: ["Hora da água! Uns goles, vai.", "Glub glub! Pega sua água.", "Seu cérebro é 75% água. Bora completar!", "Checagem de hidratação: bebeu água quando?"]
  },
  stretch: {
    en: ["Stretch time! Do this with me:", "Your body called. It wants a stretch:", "Quick stretch, 30 seconds:"],
    pt: ["Hora de alongar! Faz comigo:", "Seu corpo ligou. Quer um alongamento:", "Alongamento rapidinho, 30 segundos:"]
  },
  move: {
    en: ["Stand up! Walk around for 2 minutes.", "Time to move. Refill something, walk somewhere.", "You've been sitting a while. Up we go!"],
    pt: ["Levanta! Dá uma volta de 2 minutos.", "Hora de mexer. Vai encher a garrafa, dar uma volta.", "Faz tempo que você tá sentado. Bora levantar!"]
  },
  eyes: {
    en: ["Eye break: look at something far away for 20 s.", "20-20-20! Look 6 m away, 20 seconds."],
    pt: ["Pausa pros olhos: olhe pra longe por 20 s.", "20-20-20! Olhe a 6 m de distância por 20 segundos."]
  }
}

var NUDGE = {
  en: [["Psst... still waiting!", "Hey! Over here!", "Just a quick one, promise."],
       ["I'm not going away...", "Pleeease? 30 seconds!", "Don't make me do the sad face."]],
  pt: [["Psiu... ainda esperando!", "Ei! Aqui embaixo!", "É rapidinho, prometo."],
       ["Eu não vou embora...", "Por favooor? 30 segundinhos!", "Não me faz fazer a cara triste."]]
}

var REACT = {
  done:    { en: ["Yay! Proud of you.", "That's the spirit!", "Feeling better already?", "Nice! +1 for future you."],
             pt: ["Eba! Orgulho de você.", "É isso aí!", "Já tá se sentindo melhor?", "Boa! +1 pro você do futuro."] },
  later:   { en: ["Okay, I'll ask again in a bit.", "Fine... but I'll be back."],
             pt: ["Tá bom, pergunto de novo daqui a pouco.", "Beleza... mas eu volto."] },
  skipped: { en: ["Aww. Next time, okay?", "Skipping... noted."],
             pt: ["Poxa. Na próxima, combinado?", "Pulando... anotado."] },
  missed:  { en: ["...I'll just wait here then.", "You forgot me. It's fine. It's fine."],
             pt: ["...vou ficar aqui esperando então.", "Você me esqueceu. Tudo bem. Tudo bem."] },
  credit:  { en: ["Welcome back! That counts as a walk.", "You moved! Walk logged."],
             pt: ["Voltou! Isso conta como uma volta.", "Você se mexeu! Volta registrada."] },
  streak:  { en: ["Streak +1! Look at you go.", "Another day in the bag!"],
             pt: ["Sequência +1! Olha você!", "Mais um dia garantido!"] }
}

var INTRO = {
  en: ["Hi! I'm %1. I'll remind you to drink water, stretch and move. Click me anytime.",
       "Welcome back! Let's look after you today."],
  pt: ["Oi! Eu sou o %1. Vou te lembrar de beber água, alongar e se mexer. Clica em mim quando quiser.",
       "Que bom te ver! Bora se cuidar hoje."]
}

var CHATTER = {
  morning: { en: ["Good morning! Let's take care of you today.", "New day, new streak."],
             pt: ["Bom dia! Hoje a gente se cuida.", "Dia novo, sequência nova."] },
  day:     { en: ["Posture check! Shoulders down.", "Blink. Blink. Thanks.", "I like it here.", "You're doing great.", "Remember to unclench your jaw."],
             pt: ["Checagem de postura! Ombros pra baixo.", "Pisca. Pisca. Valeu.", "Gosto daqui.", "Você tá indo bem.", "Lembra de soltar a mandíbula."] },
  evening: { en: ["Long day? Don't forget water.", "Almost done for today?"],
             pt: ["Dia longo? Não esquece a água.", "Tá acabando o dia?"] },
  night:   { en: ["It's late... sleep is self-care too.", "Zzz... oh, you're still here?"],
             pt: ["Tá tarde... dormir também é se cuidar.", "Zzz... ué, ainda aqui?"] },
  wilting: { en: ["I'm a little thirsty... and so are you.", "Feeling droopy today."],
             pt: ["Tô com um pouquinho de sede... e você também.", "Tô murchinho hoje."] }
}

var UI = {
  en: {
    water: "Water", stretch: "Stretch", move: "Move", eyes: "Eyes",
    done: "Done", later: "Later", skip: "Skip",
    today: "Today", streak: "day streak", best: "Best", breaks: "breaks",
    next: "Next", inMin: "in %1 min", now: "now", paused: "Paused", until: "until %1",
    pause1h: "Pause 1 h", resume: "Resume", logNow: "I just did it",
    year: "Your year", less: "Less", more: "More",
    settings: "Settings", every: "every %1 min", off: "off",
    size: "Size", corner: "Corner", language: "Language", chatter: "Little remarks", roll: "Roam the screen edges", roamScreens: "Visit other monitors", climbWindows: "Walk on windows",
    hideFs: "Quiet during fullscreen", goal: "Streak goal",
    small: "Small", medium: "Medium", large: "Large",
    hide: "Hide buddy", show: "Show buddy",
    fresh: "fresh", thriving: "thriving", happy: "happy", okay: "okay", tired: "tired", wilting: "wilting",
    totals: "%1 breaks taken over %2 days",
    quiet: "Quiet hours", none: "none",
    tipNext: "Today's stretch",
    buddy: "Buddy"
  },
  pt: {
    water: "Água", stretch: "Alongar", move: "Mexer", eyes: "Olhos",
    done: "Fiz", later: "Depois", skip: "Pular",
    today: "Hoje", streak: "dias seguidos", best: "Recorde", breaks: "pausas",
    next: "Próxima", inMin: "em %1 min", now: "agora", paused: "Pausado", until: "até %1",
    pause1h: "Pausar 1 h", resume: "Retomar", logNow: "Acabei de fazer",
    year: "Seu ano", less: "Menos", more: "Mais",
    settings: "Ajustes", every: "a cada %1 min", off: "desligado",
    size: "Tamanho", corner: "Canto", language: "Idioma", chatter: "Comentários", roll: "Passear pelas bordas", roamScreens: "Visitar outros monitores", climbWindows: "Andar sobre as janelas",
    hideFs: "Silêncio em tela cheia", goal: "Meta da sequência",
    small: "Pequeno", medium: "Médio", large: "Grande",
    hide: "Esconder", show: "Mostrar",
    fresh: "descansado", thriving: "radiante", happy: "feliz", okay: "de boa", tired: "cansado", wilting: "murcho",
    totals: "%1 pausas feitas em %2 dias",
    quiet: "Horário silencioso", none: "nenhum",
    tipNext: "Alongamento de hoje",
    buddy: "Personagem"
  }
}

function pickFrom(list, seed) {
  if (!list || !list.length) return ""
  var i = Math.abs(Math.floor(seed === undefined ? Math.random() * 1e6 : seed)) % list.length
  return list[i]
}
function L(lang) { return lang === "pt" ? "pt" : "en" }

function t(key, lang, a, b) {
  var s = UI[L(lang)][key]
  if (s === undefined) s = UI.en[key] || key
  return s.replace("%1", a === undefined ? "" : a).replace("%2", b === undefined ? "" : b)
}

function stretch(tip, lang) {
  var s = STRETCHES[Math.abs(tip) % STRETCHES.length]
  var x = s[L(lang)]
  return { frame: s.frame, title: x[0], how: x[1] }
}

function call(habit, lang, seed) { return pickFrom((CALL[habit] || CALL.water)[L(lang)], seed) }
function nudge(n, lang, seed) { return pickFrom(NUDGE[L(lang)][Math.min(1, Math.max(0, n - 1))], seed) }
function react(kind, lang, seed) { return REACT[kind] ? pickFrom(REACT[kind][L(lang)], seed) : "" }

function chatter(mood, hour, lang, seed) {
  if (mood === "wilting" || mood === "tired") return pickFrom(CHATTER.wilting[L(lang)], seed)
  var part = hour < 5 ? "night" : hour < 11 ? "morning" : hour < 18 ? "day" : hour < 23 ? "evening" : "night"
  return pickFrom(CHATTER[part][L(lang)], seed)
}

function intro(first, name, lang) { return INTRO[L(lang)][first ? 0 : 1].replace("%1", name) }

// The frame a habit's call shows.
function frameFor(habit, tip) {
  if (habit === "water") return "drink"
  if (habit === "stretch") return stretch(tip, "en").frame
  if (habit === "move") return "walk"
  return "alert"
}
