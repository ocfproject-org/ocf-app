// SPDX-License-Identifier: Apache-2.0

/// Shared app guidance; not inserted into notification payloads.
const realityHabitHeading = 'Make odd moments your cue';
const realityHabitTip =
    'When something feels off, pause and run a check even if you’re sure you’re awake. A reminder is another chance to practice; the aim is to remember the check without it. Look for an unexpected result rather than assuming one check proves anything.';

const realityFlightHeading = 'A roof as a mental cue';
const realityFlightTip =
    'When you notice a roof or ceiling, stay on the ground and imagine floating toward it. This is only a thought exercise: don’t jump, climb, or approach an edge. Repeating it may help you remember the same check in a dream.';

const realityNightmareHeading = 'When a nightmare feels familiar';
const realityNightmareTip =
    'A recurring nightmare or an impossible scene can be a cue to wonder whether you’re dreaming. If you become lucid and feel ready, try changing one small detail or imagining a calmer place. You don’t have to stay in a frightening scene, and noticing doesn’t guarantee control.';

typedef RealityGuideCopy = ({
  String question,
  String intro,
  String choose,
  String heading,
  String other,
  List<(String, String)> tips,
});

/// Localizes the native guide, not saved checks or scheduled notifications.
RealityGuideCopy realityGuideCopy(String languageTag) => switch (languageTag) {
  'es' => (
    question: '¿Estoy soñando?',
    intro: 'Haz una pausa y fíjate en lo que observas de verdad. Haz una comprobación solo cuando sea seguro parar y prestar atención.',
    choose: 'Elegir una comprobación y recordatorios',
    heading: 'Crea el hábito',
    other: 'Otras comprobaciones que puedes probar',
    tips: const [
      ('Usa los momentos extraños como señal',
        'Cuando algo te parezca raro, haz una pausa y comprueba si estás soñando, aunque tengas la certeza de que estás despierto. Un recordatorio es otra oportunidad de practicar; la meta es acordarte sin él. Busca un resultado inesperado en lugar de asumir que una sola comprobación demuestra algo.'),
      ('Un techo como señal mental',
        'Cuando veas un tejado o un techo, quédate en el suelo e imagina que flotas hacia él. Es solo un ejercicio mental: no saltes, no trepes ni te acerques a un borde. Repetirlo puede ayudarte a recordar la misma comprobación en un sueño.'),
      ('Cuando una pesadilla te resulta familiar',
        'Una pesadilla recurrente o una escena imposible pueden ser una señal para preguntarte si estás soñando. Si te das cuenta de que sueñas y te sientes capaz, prueba a cambiar un pequeño detalle o a imaginar un lugar más tranquilo. No tienes que quedarte en una escena que te asusta, y darte cuenta de que sueñas no garantiza que puedas controlarla.'),
    ],
  ),
  'pt-BR' => (
    question: 'Estou sonhando?',
    intro: 'Faça uma pausa e preste atenção ao que você realmente observa. Só faça uma checagem quando for seguro parar e prestar atenção.',
    choose: 'Escolher uma checagem e lembretes',
    heading: 'Crie o hábito',
    other: 'Outras checagens para experimentar',
    tips: const [
      ('Use momentos estranhos como sinal',
        'Quando algo parecer estranho, faça uma pausa e cheque se você está sonhando, mesmo que tenha certeza de que está acordado. Um lembrete é mais uma chance de praticar; a meta é lembrar da checagem sem ele. Procure um resultado inesperado em vez de presumir que uma única checagem prova alguma coisa.'),
      ('Um teto como sinal mental',
        'Ao notar um telhado ou um teto, fique no chão e imagine que está flutuando em direção a ele. É só um exercício mental: não pule, não suba em nada nem se aproxime de uma beirada. Repetir o exercício pode ajudar você a lembrar da mesma checagem em um sonho.'),
      ('Quando um pesadelo parece familiar',
        'Um pesadelo recorrente ou uma cena impossível podem ser um sinal para se perguntar se você está sonhando. Se perceber que está sonhando e se sentir à vontade, tente mudar um pequeno detalhe ou imaginar um lugar mais tranquilo. Você não precisa permanecer numa cena assustadora, e perceber que está sonhando não garante que você consiga controlá-la.'),
    ],
  ),
  'fr' => (
    question: "Est-ce que je rêve ?",
    intro: "Faites une pause et prêtez attention à ce que vous observez réellement. Ne faites un test que lorsqu’il est possible de vous arrêter et d’y prêter attention sans danger.",
    choose: "Choisir un test et les rappels",
    heading: "Créer l’habitude",
    other: "Autres tests à essayer",
    tips: const [
      ("Faire des moments inhabituels un signal", "Lorsque quelque chose vous semble étrange, faites une pause et un test, même si vous êtes sûr d’être éveillé. Un rappel est une autre occasion de pratiquer ; le but est de vous rappeler le test sans lui. Recherchez un résultat inattendu plutôt que de supposer qu’un seul test prouve quoi que ce soit."),
      ("Un toit comme signal mental", "Lorsque vous remarquez un toit ou un plafond, restez au sol et imaginez flotter vers lui. Ce n’est qu’un exercice mental : ne sautez pas, ne grimpez pas et ne vous approchez pas d’un bord. Répéter cet exercice peut vous aider à vous souvenir du même test dans un rêve."),
      ("Lorsqu’un cauchemar semble familier", "Un cauchemar récurrent ou une scène impossible peut vous inviter à vous demander si vous rêvez. Si vous devenez lucide et vous sentez prêt, essayez de changer un petit détail ou d’imaginer un lieu plus calme. Vous n’avez pas à rester dans une scène effrayante et le fait de vous en apercevoir ne garantit pas le contrôle."),
    ],
  ),
  'zh-Hans' => (
    question: "我在做梦吗？",
    intro: "停下来，留意自己实际观察到的事物。仅在安全地停下并专心观察时进行检验。",
    choose: "选择检验和提醒",
    heading: "培养习惯",
    other: "可以尝试的其他检验",
    tips: const [
      ("将异常时刻作为提示", "当感到某件事不对劲时，即使确信自己清醒，也停下来进行检验。提醒提供另一种练习机会；目标是无需提醒也能记得执行检验。寻找出乎意料的结果，不要假设一次检验就能证明什么。"),
      ("将屋顶作为心理提示", "注意到屋顶或天花板时，站在地面上，想象自己朝它漂浮。这只是思维练习：切勿跳跃、攀爬或接近边缘。重复练习可能有助于在梦中记起同样的检验。"),
      ("当噩梦似曾相识时", "反复出现的噩梦或不可能的场景可以提醒您思考自己是否正在做梦。如果意识到自己在做梦，并觉得准备好了，可以尝试改变一个小细节，或想象一个更平静的地方。不必停留在令人恐惧的场景中，意识到自己在做梦也不保证能够控制它。"),
    ],
  ),
  _ => (
    question: 'Am I dreaming?',
    intro: 'Pause and notice what you actually observe. Try a check only when it is safe to stop and pay attention.',
    choose: 'Choose check and reminders',
    heading: 'Build the habit',
    other: 'Other checks to try',
    tips: const [
      (realityHabitHeading, realityHabitTip),
      (realityFlightHeading, realityFlightTip),
      (realityNightmareHeading, realityNightmareTip),
    ],
  ),
};
