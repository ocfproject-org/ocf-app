// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'visual_practice_labs.dart';
import 'visual_guided_pacing.dart';

/// Offline visual-study instructions, shown in the admitted guided visual
/// selector. Reading this guide does not open a renderer or start audio.
class VisualPracticeGuideButton extends StatelessWidget {
  const VisualPracticeGuideButton({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = VisualPracticeCopy.of(context);
    String t(String en, String es, String pt, String fr) =>
        copy.t(en, es, pt, fr);
    final title = t(
      'Visual practice help',
      'Ayuda de práctica visual',
      'Ajuda da prática visual',
      'Aide à la pratique visuelle',
    );
    return OutlinedButton.icon(
      key: const Key('visual-practice-guide'),
      icon: const Icon(Icons.help_outline),
      label: Text(title),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          scrollable: true,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                pacingCopy(context, 'Detailed 3D', '3D detallado', '3D detalhado',
                  '3D détaillée', '精细 3D'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                t(
                  'Drag to rotate, pinch to zoom and choose Seated, Standing or Lying down. Play or pause the visual. REBAL circulates around the body; Energy Ball expands from the heart. Turn on the seven named chakras or one of five Living Body Map layers, choose a region, or change color and rendering quality. Save keeps the appearance on this device.',
                  'Arrastra para girar, pellizca para ampliar y elige la postura sentada, de pie o tumbada. Inicia o pausa la imagen. REBAL circula alrededor del cuerpo; la esfera se expande desde el corazón. Activa los siete chakras con nombre o una de las cinco capas del mapa del cuerpo vivo, elige una región o cambia el color y la calidad gráfica. Guardar conserva la apariencia en este dispositivo.',
                  'Arraste para girar, faça o gesto de pinça para ampliar e escolha a postura sentada, em pé ou deitada. Inicie ou pause a imagem. O REBAL circula ao redor do corpo; a esfera se expande a partir do coração. Ative os sete chakras identificados ou uma das cinco camadas do mapa do corpo vivo, escolha uma região ou altere a cor e a qualidade gráfica. Salvar mantém a aparência neste dispositivo.',
                  'Faites glisser pour tourner, pincez pour zoomer et choisissez une posture assise, debout ou allongée. Lancez ou mettez l’image en pause. Le REBAL circule autour du corps ; la boule s’étend depuis le cœur. Activez les sept chakras nommés ou l’une des cinq couches de la carte du corps vivant, choisissez une région ou changez la couleur et la qualité graphique. Enregistrer conserve l’apparence sur cet appareil.',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'Try timed visual cues. Pick Practice pacing for the duration of the entire cycle and whether to repeat it. Optional audio uses its absolute session clock, but is not matched to a recording; audio continues independently.',
                  'Prueba las señales visuales temporizadas. Elige el ritmo y si quieres repetir el ciclo. El audio opcional usa el reloj total de la sesión, pero no está sincronizado con una grabación; el audio continúa independientemente.',
                  'Experimente os sinais visuais temporizados. Escolha o ritmo e se quer repetir o ciclo. O áudio opcional usa o tempo total da sessão, mas não está sincronizado com uma gravação; o áudio continua independentemente.',
                  'Essayez les repères visuels minutés. Choisissez le rythme et la répétition du cycle. Le son facultatif suit l’horloge totale de la séance, sans correspondance avec un enregistrement ; il continue indépendamment.',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                t(
                  'Energy Bar Tool · Focus 10',
                  'Barra de energía · Focus 10',
                  'Barra de energia · Focus 10',
                  'Barre d’énergie · Focus 10',
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                t(
                  'The original lesson has 16 selectable steps and captions. Choose its pace before playing. Choose a hand, posture or Close-up, then play, pause or use the position slider and step controls. The colors orange, yellow, green, blue and red each return to white. The current speeds up without a rapid-flashing demonstration.',
                  'La lección original tiene 16 pasos seleccionables y textos. Elige su ritmo antes de reproducir. Elige una mano, postura o primer plano e inicia, pausa o usa el control de posición y los pasos. Los colores naranja, amarillo, verde, azul y rojo vuelven al blanco cada vez. La corriente se acelera sin una demostración de destellos rápidos.',
                  'A lição original tem 16 etapas selecionáveis e legendas. Escolha seu ritmo antes de reproduzir. Escolha uma mão, postura ou close e inicie, pause ou use o controle de posição e as etapas. As cores laranja, amarelo, verde, azul e vermelho voltam ao branco a cada vez. A corrente se acelera sem uma demonstração de flashes rápidos.',
                  'La leçon originale comporte 16 étapes sélectionnables et des sous-titres. Choisissez une main, une posture ou le gros plan, puis lancez, mettez en pause ou utilisez le curseur et les étapes. L’orange, le jaune, le vert, le bleu et le rouge reviennent chaque fois au blanc. Le courant accélère sans démonstration de clignotements rapides.',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                t(
                  'Optional audio',
                  'Audio opcional',
                  'Áudio opcional',
                  'Son facultatif',
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                t(
                  'In Audio settings, choose an eligible Focus bed, your own narration, or both, with separate volumes. The bed repeats and narration plays once. Choose a longer 3D practice duration if desired; the Energy Bar lesson scales to longer narration, not automatically to speech. Use the explicit play, pause, resume and stop controls. Neither study supplies a recording or requires audio.',
                  'En Ajustes de audio elige una base Focus compatible, tu propia narración o ambas, con volúmenes separados. La base se repite y la narración se reproduce una vez. Si quieres, alarga la práctica 3D; la lección de la barra se ajusta a una narración más larga, no automáticamente al habla. Usa los controles de iniciar, pausar, reanudar y detener. Ningún estudio incluye una grabación ni requiere audio.',
                  'Em Ajustes de áudio, escolha uma base Focus compatível, sua própria narração ou ambas, com volumes separados. A base se repete e a narração toca uma vez. Se desejar, aumente a duração da prática 3D; a lição da barra se ajusta a uma narração mais longa, não automaticamente à fala. Use os controles de iniciar, pausar, retomar e parar. Nenhum estudo fornece uma gravação nem exige áudio.',
                  'Dans Réglages audio, choisissez une base Focus compatible, votre propre narration ou les deux, avec des volumes séparés. La base se répète et la narration joue une fois. Prolongez la pratique 3D si vous le souhaitez ; la leçon de la barre s’étire pour une narration plus longue, sans alignement automatique sur la parole. Utilisez les commandes de lecture, pause, reprise et arrêt. Aucune étude ne fournit d’enregistrement ni ne demande de son.',
                ),
              ),
              const SizedBox(height: 12),
              Text(pacingCopy(context,
                'Practice pacing: choose 5–30 minute presets or custom 1–60 minutes (Energy Bar 2–60). Repeat is on initially; turn it off for one cycle. Fullscreen hides setup; inactive controls fade after three seconds. Tap the screen to reveal them. Audio is never started or repeated automatically.',
                'Ritmo: elige 5–30 minutos o 1–60 personalizados (barra 2–60). Repetir está activo al inicio; desactívalo para un ciclo. Pantalla completa oculta ajustes; los controles desaparecen tras tres segundos sin actividad. Toca la pantalla para mostrarlos. El audio no se inicia ni repite automáticamente.',
                'Ritmo: escolha 5–30 minutos ou 1–60 personalizados (barra 2–60). Repetir está ativo inicialmente; desative para um ciclo. Tela cheia oculta ajustes; os controles desaparecem após três segundos sem atividade. Toque na tela para mostrá-los. O áudio não inicia nem repete automaticamente.',
                'Rythme : choisissez 5–30 minutes ou 1–60 personnalisées (barre 2–60). Répéter est actif au départ ; désactivez pour un cycle. Plein écran masque les réglages ; les commandes disparaissent après trois secondes sans activité. Touchez l’écran pour les afficher. Le son ne démarre ni ne se répète automatiquement.',
                '练习节奏：选择 5–30 分钟预设或自定义 1–60 分钟（能量棒 2–60）。默认重复，可关闭以完成一次循环。全屏隐藏设置；三秒无操作后隐藏控件。轻触屏幕即可显示。音频不会自动启动或重复。')),
              Text(
                t(
                  'Use the eye icon to hide imagery or the layers icon for a lightweight view. Reduced motion is optional. Visuals are symbolic, silent by default and offline after installation; selected audio must already be available. Going to the background pauses audio; resume explicitly on return. Use other playback options for ordinary practice.',
                  'Usa el icono del ojo para ocultar las imágenes o el de capas para una vista sencilla. El movimiento reducido es opcional. Las imágenes son simbólicas, silenciosas por defecto y sin conexión después de instalar; el audio elegido debe estar disponible. Pasar a segundo plano pausa el audio; reanúdalo al volver. Usa las otras opciones de reproducción para la práctica habitual.',
                  'Use o ícone de olho para ocultar as imagens ou o de camadas para uma vista simples. Movimento reduzido é opcional. As imagens são simbólicas, silenciosas por padrão e offline após instalar; o áudio selecionado já deve estar disponível. Ir para segundo plano pausa o áudio; retome ao voltar. Use as outras opções de reprodução para a prática habitual.',
                  'Utilisez l’icône en forme d’œil pour masquer les images ou celle des couches pour une vue simple. La réduction des mouvements est facultative. Les images sont symboliques, silencieuses par défaut et hors ligne après installation ; le son choisi doit être disponible. Le passage en arrière-plan met le son en pause ; reprenez-le à votre retour. Utilisez les autres options de lecture pour la pratique ordinaire.',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t('Close', 'Cerrar', 'Fechar', 'Fermer')),
            ),
          ],
        ),
      ),
    );
  }
}
