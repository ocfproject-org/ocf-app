// SPDX-License-Identifier: Apache-2.0

/// Translated native guide content, keyed by the same stable article and
/// section IDs as the English offline reader. Quick Play uses the UI ARBs.
typedef NativeHelpSectionCopy = ({String title, List<String> paragraphs});
typedef NativeHelpArticleCopy = ({
  String title,
  Map<String, NativeHelpSectionCopy> sections,
});

const nativeHelpCopy = <String, Map<String, NativeHelpArticleCopy>>{
  'es': {
    'app-start': (
      title: 'Empieza aquí en la app',
      sections: {
        'first-listen': (
          title: 'Elige tu primera grabación',
          paragraphs: [
            'Abre {{playTab}} → {{browseOfficial}}. Busca {{preparationTitle}}, abre los detalles de la grabación y toca Reproducir. Empieza por ahí antes de aprender una función, salvo que su guía indique lo contrario.',
            'Abre los detalles de una función para consultar su descripción, sus claves y cómo practicarla. Pendiente y Favorita te ayudan a encontrarla de nuevo. Escuchar por completo una grabación oficial marca esa edición concreta como aprendida, también con Smart Play. Empezar, detenerte antes del final o saltarte partes que no has escuchado no la marca. También puedes marcarla o desmarcarla manualmente.',
            'Antes de reproducir, usa la Prueba estéreo en {{settingsTab}} o el aviso de estéreo de Reproducir si aún aparece. Usa auriculares estéreo, mantén el volumen a un nivel cómodo y escucha en un lugar donde puedas prestar atención a la grabación.',
          ],
        ),
      },
    ),
    'app-smart-play': (
      title: 'Usa Smart Play en la app',
      sections: {
        'choose-guidance': (
          title: 'Cambia la guía de una sesión',
          paragraphs: [
            'Abre {{playTab}} → {{browseOfficial}}, elige una sesión y abre los ajustes de Smart Play en los detalles de la grabación. Si no aparecen, consulta Edición de la grabación. Solo las grabaciones compatibles ofrecen Smart Play. {{preparationTitle}} y las ediciones anteriores usan la grabación original.',
            'Cambia una o varias secciones disponibles y toca Reproducir con estas opciones. Deja una sección en Original para mantenerla sin cambios. Antes de reproducir, activa Recordar estas opciones para esta sesión si quieres que la app las conserve.',
            'Usar como opción predeterminada de la app inicia las próximas sesiones de Smart Play con esas mismas opciones cuando estén disponibles. Las opciones guardadas para una grabación específica tienen prioridad. Revisa o borra la configuración en {{settingsTab}} → Smart Play predeterminado. Esto no cambia el botón Reproducir original ni descarga nada por sí solo.',
            'La app prepara la edición en tu dispositivo y descarga el audio necesario la primera vez que la reproduces. Para escuchar la grabación sin editar, vuelve a los detalles y toca Reproducir. Guardar para escuchar sin conexión guarda la grabación original, no una edición completa de Smart Play.',
          ],
        ),
        'website-choices': (
          title: 'Usa las opciones guardadas en el sitio web',
          paragraphs: [
            'En la app, ve a {{settingsTab}} → Importar copia del sitio web y revisa el archivo antes de importarlo. En la pantalla de Smart Play de la grabación correspondiente, elige Usar opciones importadas para esta sesión o Usar configuración predeterminada importada del sitio web, si aparecen. Revisa las opciones y toca Reproducir con estas opciones.',
          ],
        ),
      },
    ),
    'app-offline': (
      title: 'Guarda una grabación para escuchar sin conexión',
      sections: {
        'keep-offline': (
          title: 'Guarda una grabación original',
          paragraphs: [
            'Con conexión, abre los detalles de la grabación y toca Guardar para escuchar sin conexión. Cuando la app confirme que se ha guardado, toca Reproducir. Reproducir la última edición desde la lista permite empezar de inmediato, pero no guarda una copia permanente.',
            'Puedes salir de la pantalla mientras se guarda la grabación. En Android, despliega la notificación de descarga para ver los archivos activos y su progreso si tienes las notificaciones activadas. Si Android detiene la app o se pierde la conexión, vuelve a abrir la misma grabación e inténtalo de nuevo. La app reutiliza los archivos verificados y reanuda el audio parcial cuando el servidor lo permite.',
            'La Biblioteca contiene el audio que añades o grabas. Guardar para escuchar sin conexión no crea una copia editable ni descarga una edición completa.',
          ],
        ),
        'offline-edition': (
          title: 'Descarga una edición',
          paragraphs: [
            'Abre {{playTab}} → {{browseOfficial}} → Ediciones sin conexión. Elige un formato de grabación. Conserva las bases de Enfoque compartidas si quieres crear sesiones personalizadas sin conexión. Desactívalas si prefieres una descarga más pequeña, solo para reproducir. Smart Play es opcional.',
            'Puedes salir y volver a la misma descarga en curso. Para detenerla por ahora, toca Pausar descarga. Vuelve a abrir la misma edición y formato y elige Reanudar o reparar edición. OCF conserva los archivos que ya ha verificado.',
            'Elige otra edición o formato y toca Poner descarga en cola para que espere a la descarga en curso. Si aparece un error, resuélvelo y reintenta la descarga en curso antes de continuar con la cola. Reiniciar OCF borra las peticiones en espera, pero conserva los archivos verificados y el punto de reanudación de la edición actual.',
          ],
        ),
      },
    ),
    'app-create': (
      title: 'Crea una sesión personalizada',
      sections: {
        'timeline': (
          title: 'Crea una mezcla o una línea de tiempo',
          paragraphs: [
            'Abre Crear → Crear una mezcla personalizada para superponer audio, o Crear → Crear una línea de tiempo de sesión para ordenar los bloques. Añade tu propio audio desde la Biblioteca o elige una base oficial de Enfoque en un bloque editable. En una mezcla personalizada, elige ruido, lluvia u oleaje en Sonido de fondo y ajusta su nivel sin sustituir las otras tres capas.',
            'Los detalles de algunas grabaciones oficiales ofrecen Crear una copia editable. Esto abre una plantilla personalizada aparte y no modifica la grabación original. Para cambiar la guía de una sola reproducción compatible, usa los ajustes de Smart Play.',
            'Deja sin nombre un bloque nuevo de la línea de tiempo para asignarle el siguiente número de bloque disponible, o escribe tu propio nombre. Desde la Biblioteca, reemplaza una base de fondo en toda la línea de tiempo de trabajo de una sola vez. Restablece solo la línea de tiempo de trabajo para empezar de nuevo sin borrar sesiones guardadas, bloques reutilizables ni grabaciones.',
          ],
        ),
      },
    ),
    'app-player': (
      title: 'Reproducción y temporizadores',
      sections: {
        'transport': (
          title: 'Controla el audio actual',
          paragraphs: [
            'En reproducción muestra el audio actual. Pausar conserva tu posición y Reanudar continúa desde ahí. Detener termina la sesión. Si la grabación tiene una sola línea de tiempo que permite desplazarte, arrastra el control de posición.',
            'En Crear → Reproducir audio local o sonido de fondo, elige una grabación o un sonido estéreo de ruido, lluvia u oleaje y configura un Temporizador de sueño antes de empezar. El tiempo no transcurre mientras está en pausa. Continúa cuando tocas Reanudar. El minirreproductor mantiene disponibles los controles básicos mientras navegas por la app.',
          ],
        ),
        'visualizer': (
          title: 'Usa el Visualizador opcional',
          paragraphs: [
            'Si tu versión muestra Visualizador en En reproducción, puedes abrirlo mientras suena cualquier audio. Las imágenes son opcionales. Antes de usarlo por primera vez, lee el aviso de destellos y movimiento y decide si quieres iniciarlo. Al cerrar el Visualizador, el audio continúa.',
            'Una vez que elijas iniciarlo, Original MilkDrop se descarga una sola vez y funciona sin conexión cuando el paquete está listo. Elige un patrón visual o define un intervalo de rotación en la galería. Toca la imagen en pantalla completa para volver a ver los controles o pulsa Atrás para volver a En reproducción.',
            'Cuando esté disponible Fuente visual, Audio sigue la señal de reproducción. Señal independiente anima MilkDrop sin seguir el audio, mientras que Flujo suave utiliza su propia animación. Referencia de perfil Focus es una referencia lenta elegida manualmente, no sincronizada en fase con la base. Estéreo medido es experimental: sigue automáticamente un único par fiable o te permite elegir una capa medida si hay varios pares distintos. Cuando no hay una capa elegida fiable, usa movimiento visual independiente identificado como tal. Estas opciones solo afectan a las imágenes, no al audio.',
          ],
        ),
      },
    ),
    'app-stereo': (
      title: 'Comprueba tus auriculares',
      sections: {
        'left-right': (
          title: 'Prueba ambos canales antes de escuchar',
          paragraphs: [
            'Usa auriculares estéreo y pon el volumen a un nivel cómodo. Toca Reproducir tono izquierdo y luego Reproducir tono derecho. Deberías oír cada tono solo en el lado indicado.',
            'Si oyes ambos tonos por los dos lados, revisa el ajuste de audio mono del dispositivo. Si los lados están invertidos, comprueba cómo llevas los auriculares. La prueba es opcional y no inicia una sesión.',
          ],
        ),
      },
    ),
    'app-library': (
      title: 'Gestiona tu Biblioteca',
      sections: {
        'audio-files': (
          title: 'Añade audio que ya tienes',
          paragraphs: [
            'Usa Añadir WAV, FLAC o MP3 para copiar un archivo a la Biblioteca de la app. Abrir audio para recortar permite crear un fragmento sin guardar todo el archivo original en la Biblioteca.',
            'Usa tu audio en una mezcla o línea de tiempo en Crear. Para guardar una copia completa de tus datos de práctica locales, ve a {{settingsTab}} → Copia de seguridad y restauración de la app.',
          ],
        ),
      },
    ),
    'app-trim': (
      title: 'Recorta audio sin modificar el original',
      sections: {
        'select-a-range': (
          title: 'Elige un intervalo y escúchalo',
          paragraphs: [
            'Arrastra los marcadores de inicio y fin o usa Tiempos precisos. Toca el gráfico para mover el cursor de reproducción. Amplía la vista y arrastra horizontalmente para desplazarte sin mover los marcadores de corte.',
            'Usa Escuchar selección antes de guardar. Guarda un fragmento en la Biblioteca o expórtalo como WAV para conservar solo el intervalo seleccionado. El original no cambia.',
          ],
        ),
      },
    ),
    'app-voices': (
      title: 'Graba y reutiliza audio hablado',
      sections: {
        'voice-takes': (
          title: 'Graba una vez y reutiliza lo que te sirva',
          paragraphs: [
            'Abre Crear → Grabar un fragmento hablado para preparar audio para una mezcla. Detén la grabación y escucha el borrador antes de guardarlo. Descártalo si prefieres grabar otra toma.',
            'Abre Crear → {{sharedVoice}} para grabar las indicaciones comunes con antelación o retomar donde lo dejaste. Puedes parar en cualquier momento y las tomas aceptadas seguirán disponibles. {{buildPersonalFunction}} también te guía por las indicaciones. Las tomas compartidas aceptadas se pueden reutilizar cuando se ofrece la misma indicación. El texto específico de cada función se guarda aparte.',
            'Tras grabar una toma guiada, abre {{settingsTab}} de voz opcionales. Reducir el ruido grave y Nivelar el volumen de la toma funcionan por separado. Escucha hasta el final la versión que elijas antes de aceptarla. Si aceptas una copia ajustada, la app conserva el original en la Biblioteca.',
            'Al completar una Función personal compatible creada a partir de una plantilla de grabación, la app puede marcar como aprendida la función en la que se basa. Esto también funciona con una Función personal guardada completa; no cuenta como una reproducción de la grabación oficial.',
          ],
        ),
      },
    ),
    'app-practice': (
      title: 'Usa Afirmaciones y Mi mañana',
      sections: {
        'morning-routine': (
          title: 'Elige lo que quieres tener a mano',
          paragraphs: [
            'Abre {{playTab}} → Afirmaciones para buscar una frase, marcarla como favorita o crear una propia. Mi mañana puede mostrar las afirmaciones y claves que elijas en el orden que prefieras.',
            'Fija solo las pistas guardadas que quieras tener en Mi mañana. Cada pista se reproduce al tocarla. La app no reproduce automáticamente toda la lista. Desfijar una pista no borra la sesión guardada.',
          ],
        ),
      },
    ),
    'app-reminders': (
      title: 'Configura recordatorios de práctica',
      sections: {
        'reminder-controls': (
          title: 'Elige cuándo te sirven los recordatorios',
          paragraphs: [
            'En Android, abre {{settingsTab}} → Recordatorios de práctica. Activa solo los recordatorios que quieras y permite las notificaciones si Android lo solicita. Usa los controles de horario para elegir cuándo pueden llegar.',
            'Un recordatorio no inicia audio. Desactiva los recordatorios que ya no quieras. La configuración y los horarios se guardan en el dispositivo.',
          ],
        ),
        'bedtime-cues': (
          title: 'Usa un aviso suave a la hora de dormir',
          paragraphs: [
            'En Android, abre {{settingsTab}} → Recordatorios de práctica → Sinais noturnos. Actívalos solo si quieres recibir notificaciones en el horario que elijas. Selecciona un intervalo, un máximo por noche y Campanilla suave o Campana suave. Usa primero Escuchar tono de prueba.',
            'Puedes combinar el tono con una comprobación como Tótem personal. El primer aviso no llega antes de que transcurra un intervalo desde el inicio del horario. Android puede retrasarlo u omitirlo. Se respetan el volumen de notificaciones y No molestar. El horario se basa en el reloj, no detecta el sueño ni la fase REM.',
            'Para dejar de recibir avisos, desactiva Sinais noturnos y guarda. Son distintos de las comprobaciones de realidad diurnas y del tono de sueño de una sola vez.',
          ],
        ),
      },
    ),
    'app-reality': (
      title: 'Practica una comprobación de realidad',
      sections: {
        'reminder-practice': (
          title: 'Elige una comprobación y hazla',
          paragraphs: [
            'Una comprobación de realidad es una breve pausa para considerar si podrías estar soñando. Detente, mira a tu alrededor y haz una comprobación en vez de descartar el recordatorio sin más.',
            'Por ejemplo, lee una línea breve, aparta la mirada y vuelve a leerla, o recuerda cómo llegaste al lugar en el que estás. Hazlo solo si puedes detenerte sin peligro.',
            'En Android, abre {{playTab}} → {{realityChecks}} → Elegir comprobación y recordatorios. Elige un tipo de comprobación, lee la vista previa de la notificación y configura y guarda el horario. El recordatorio mostrará la instrucción elegida. Las notificaciones son opcionales. Las tarjetas de práctica funcionan sin ellas.',
          ],
        ),
        'check-combinations': (
          title: 'Combina comprobaciones en un solo recordatorio',
          paragraphs: [
            'En Android, ve a {{playTab}} → {{realityChecks}} → Elegir comprobación y recordatorios. Elige varias para mostrarlas juntas o escoge al azar dos o tres de tu selección en cada recordatorio. Despliega la notificación para ver la lista.',
            'Usa Añadir comprobación personalizada para escribir tu propio nombre e instrucción. Después, guarda los recordatorios. El texto se queda en este dispositivo. Si Android oculta los detalles de las notificaciones en la pantalla de bloqueo, solo aparece Comprobación de realidad.',
          ],
        ),
        'odd-moments': (
          title: 'Usa los momentos extraños como señal',
          paragraphs: [
            'Cuando algo te resulte raro, haz una pausa y compruébalo aunque estés seguro de que estás despierto. Un recordatorio es otra oportunidad para practicar. La idea es acordarte sin él. Busca un resultado inesperado en lugar de dar por hecho que una sola comprobación demuestra algo.',
          ],
        ),
        'mental-flight': (
          title: 'Un techo como señal mental',
          paragraphs: [
            'Cuando veas un tejado o un techo, quédate en el suelo e imagina que flotas hacia él. Es solo un ejercicio mental: no saltes, trepes ni te acerques a un borde. Repetirlo puede ayudarte a recordar esa misma comprobación en un sueño.',
          ],
        ),
        'nightmares': (
          title: 'Cuando una pesadilla te resulta familiar',
          paragraphs: [
            'Una pesadilla recurrente o una escena imposible pueden señalarte que quizá estés soñando. Si te das cuenta y te sientes preparado, prueba a cambiar un detalle pequeño o imagina un lugar más tranquilo. No tienes que quedarte en una escena aterradora, y darte cuenta no garantiza que puedas controlarla.',
          ],
        ),
      },
    ),
    'app-session-files': (
      title: 'Elige cómo exportar una sesión',
      sections: {
        'export-types': (
          title: 'Receta, ZIP o audio final',
          paragraphs: [
            'Exporta una receta JSON para guardar las instrucciones de la línea de tiempo o mezcla. Exporta la sesión en ZIP para llevar la receta y el audio seleccionado a otra copia de la app. Revisa lo que incluyes.',
            'Exportar audio combinado genera un único FLAC para escuchar, no una sesión editable. Para guardar los ajustes de la app y otros datos locales de práctica, usa Copia de seguridad y restauración de la app.',
          ],
        ),
      },
    ),
    'app-backup': (
      title: 'Haz una copia de seguridad o restaura tus datos',
      sections: {
        'safe-restore': (
          title: 'Revisa antes de restaurar',
          paragraphs: [
            'Toca {{backupPrepare}} y revisa qué incluir. Selecciona {{backupChooseDestination}} antes de preparar la copia. OCF prepara, guarda y verifica el archivo allí, sin abrir un segundo selector, y luego te muestra su ubicación. Mantén el archivo en privado porque puede contener tus propios ajustes y grabaciones.',
            'En Android, si las notificaciones están permitidas, un aviso silencioso abre los detalles de la copia verificada incluso después de reiniciar OCF. El nombre del archivo y el proveedor quedan ocultos en una pantalla de bloqueo privada. Una notificación bloqueada o desactivada no impide guardar.',
            'Elige {{backupAllPortable}} cuando quieras restaurar los elementos fijados en {{myMorning}} desde una copia completa. Revisa qué se añadirá a tu Biblioteca antes de confirmar. Si una copia antigua solo recuperó el audio, elige esa grabación de voz en {{recAffirmations}} y guárdala con la opción de fijarla en {{myMorning}} activada.',
          ],
        ),
      },
    ),
    'app-website-backup': (
      title: 'Trae los ajustes del sitio web a la app',
      sections: {
        'website-import': (
          title: 'Importa sin sustituir los datos de la app',
          paragraphs: [
            'Exporta desde Preferencias → Copia de seguridad del sitio en el sitio web. En la app, abre {{settingsTab}} → Importar copia del sitio web, elige el archivo y revisa su contenido antes de confirmar.',
            'Esto sirve para ajustes y elementos guardados del sitio web, no para grabaciones de la app ni audio de sesiones personalizadas. Usa Copia de seguridad y restauración de la app para mover sus datos.',
          ],
        ),
      },
    ),
  },
  'pt-BR': {
    'app-start': (
      title: 'Comece aqui no app',
      sections: {
        'first-listen': (
          title: 'Escolha sua primeira gravação',
          paragraphs: [
            'Abra {{playTab}} → {{browseOfficial}}. Busque {{preparationTitle}}, abra os detalhes da gravação e toque em Reproduzir. Comece por ela antes de aprender uma função, a menos que o guia indique outra coisa.',
            'Abra os detalhes de uma função para ver a descrição, os comandos e as formas de praticar. Para fazer e Favorita ajudam você a encontrá-la de novo. Ouvir uma gravação oficial inteira marca aquela edição como aprendida, inclusive com Smart Play. Iniciar, parar antes do fim ou pular partes que você não ouviu não marca a edição. Você também pode marcar ou desmarcar manualmente.',
            'Antes de reproduzir, use o Teste estéreo nas {{settingsTab}} ou a dica de áudio estéreo em {{playTab}}, se ainda aparecer. Use fones de ouvido estéreo, mantenha o volume confortável e escolha um lugar onde possa dar atenção à gravação.',
          ],
        ),
      },
    ),
    'app-smart-play': (
      title: 'Use o Smart Play no app',
      sections: {
        'choose-guidance': (
          title: 'Mude a orientação de uma sessão',
          paragraphs: [
            'Abra {{playTab}} → {{browseOfficial}}, escolha uma sessão e abra os ajustes do Smart Play nos detalhes da gravação. Se não aparecerem, confira a Edição da gravação. Apenas gravações compatíveis oferecem Smart Play. {{preparationTitle}} e as edições anteriores usam a gravação original.',
            'Altere uma ou mais seções disponíveis e toque em Reproduzir com estas opções. Deixe uma seção em Original para mantê-la como está. Se quiser guardar as opções, ative Lembrar estas opções para esta sessão antes de reproduzir.',
            'Usar como padrão do app inicia as próximas sessões de Smart Play com as mesmas opções quando estiverem disponíveis. As opções salvas para uma gravação específica têm prioridade. Revise ou apague o padrão em Ajustes → Padrão do Smart Play. Isso não muda o botão Reproduzir original nem baixa nada por conta própria.',
            'O app prepara a edição no seu dispositivo e baixa o áudio necessário na primeira reprodução. Para ouvir a gravação sem alterações, volte aos detalhes e toque em Reproduzir. Salvar para ouvir offline guarda a gravação original, não uma edição completa do Smart Play.',
          ],
        ),
        'website-choices': (
          title: 'Use as opções salvas no site',
          paragraphs: [
            'No app, acesse {{settingsTab}} → Importar backup do site e confira o arquivo antes de importá-lo. Na tela do Smart Play da gravação correspondente, escolha Usar opções importadas nesta sessão ou Usar padrão importado do site, se aparecerem. Confira as opções e toque em Reproduzir com estas opções.',
          ],
        ),
      },
    ),
    'app-offline': (
      title: 'Salve uma gravação para ouvir offline',
      sections: {
        'keep-offline': (
          title: 'Salve uma gravação original',
          paragraphs: [
            'Com conexão, abra os detalhes da gravação e toque em Salvar para ouvir offline. Quando o app confirmar que ela foi salva, toque em Reproduzir. Reproduzir a edição mais recente na lista serve para começar a ouvir, não para guardar uma cópia permanente.',
            'Você pode sair da tela enquanto a gravação é salva. No Android, expanda a notificação de download para ver os arquivos ativos e seu progresso, se as notificações estiverem ativadas. Se o Android fechar o app ou a conexão cair, reabra a mesma gravação e tente novamente. O app reaproveita os arquivos verificados e retoma o áudio parcial quando o servidor permite.',
            'A Biblioteca guarda o áudio que você adiciona ou grava. Salvar para ouvir offline não cria uma cópia editável nem baixa uma edição inteira.',
          ],
        ),
        'offline-edition': (
          title: 'Baixe uma edição',
          paragraphs: [
            'Abra {{playTab}} → {{browseOfficial}} → Edições offline. Escolha um formato de gravação. Mantenha as bases compartilhadas de Foco se quiser montar sessões personalizadas offline ou desative-as para baixar menos arquivos, só para reprodução. O Smart Play é opcional.',
            'Você pode sair da tela e voltar ao mesmo download em andamento. Para parar por enquanto, toque em Pausar download. Reabra a mesma edição e o mesmo formato e escolha Retomar ou reparar edição. O OCF mantém os arquivos que já verificou.',
            'Escolha outra edição ou formato e toque em Colocar download na fila para aguardar o pedido em andamento. Resolva qualquer erro e tente novamente o pedido atual antes de continuar a fila. Reiniciar o OCF limpa os pedidos em espera, mas mantém os arquivos verificados e o ponto de retomada da edição atual.',
          ],
        ),
      },
    ),
    'app-create': (
      title: 'Monte uma sessão personalizada',
      sections: {
        'timeline': (
          title: 'Monte uma mixagem ou linha do tempo',
          paragraphs: [
            'Abra Criar → Montar uma mixagem personalizada para sobrepor áudios ou Criar → Montar uma linha do tempo de sessão para organizar os blocos. Adicione seu áudio da Biblioteca ou escolha uma base oficial de Foco em um bloco editável. Em uma mixagem personalizada, escolha ruído, chuva ou ondas do mar em Som de fundo e ajuste o nível sem substituir as outras três camadas.',
            'Os detalhes de algumas gravações oficiais oferecem Montar uma cópia editável. Isso abre um modelo personalizado separado e não muda a gravação original. Para mudar a orientação de uma única reprodução compatível, use os ajustes do Smart Play.',
            'Deixe um novo bloco da linha do tempo sem nome para receber o próximo número de bloco disponível, ou digite um nome próprio. Na Biblioteca, substitua uma base de fundo em toda a linha do tempo de trabalho de uma só vez. Redefina apenas a linha do tempo de trabalho para recomeçar sem apagar sessões salvas, blocos reutilizáveis ou gravações.',
          ],
        ),
      },
    ),
    'app-player': (
      title: 'Reprodução e temporizadores',
      sections: {
        'transport': (
          title: 'Controle o áudio atual',
          paragraphs: [
            'Em reprodução mostra o áudio atual. Pausar mantém a posição. Continuar retoma de onde você parou. Parar encerra a sessão. Se a gravação tiver uma única linha do tempo que permita avançar ou voltar, arraste o controle de posição.',
            'Em Criar → Reproduzir áudio local ou som de fundo, escolha uma gravação ou um som estéreo de ruído, chuva ou ondas do mar e defina um Temporizador de sono antes de começar. O tempo não corre enquanto está pausado. A contagem continua após tocar em Continuar. O minirreprodutor mantém os controles básicos disponíveis enquanto você navega.',
          ],
        ),
        'visualizer': (
          title: 'Use o Visualizador opcional',
          paragraphs: [
            'Se a sua versão mostrar Visualizador em Em reprodução, você pode abri-lo enquanto qualquer áudio estiver tocando. As imagens são opcionais. Antes de usar pela primeira vez, leia o aviso sobre luzes piscantes e movimento e escolha se quer iniciar. Fechar o Visualizador não interrompe o áudio.',
            'Depois de escolher iniciar, o Original MilkDrop é baixado uma única vez. Quando o pacote estiver pronto, ele também funciona offline. Escolha um padrão visual ou defina um intervalo de rotação na galeria. Toque na imagem em tela cheia para mostrar os controles novamente ou volte para a tela Em reprodução.',
            'Quando Fonte visual estiver disponível, Áudio segue o sinal de reprodução. Sinal independente anima o MilkDrop sem seguir o áudio, enquanto Fluxo suave usa sua própria animação. Referência de perfil Focus é uma referência lenta escolhida manualmente, sem sincronização de fase com a base. Estéreo medido é experimental: acompanha automaticamente um único par confiável ou permite escolher uma camada medida quando há vários pares distintos. Quando não há uma camada escolhida confiável, usa movimento visual independente identificado como tal. Essas opções afetam apenas as imagens, não o áudio.',
          ],
        ),
      },
    ),
    'app-stereo': (
      title: 'Confira seus fones de ouvido',
      sections: {
        'left-right': (
          title: 'Teste os dois canais antes de ouvir',
          paragraphs: [
            'Use fones de ouvido estéreo e deixe o volume confortável. Toque em Reproduzir tom esquerdo e depois em Reproduzir tom direito. Cada tom deve sair apenas do lado indicado.',
            'Se ouvir cada tom nos dois lados, confira o ajuste de áudio mono do dispositivo. Se os lados estiverem invertidos, confira como os fones estão colocados. O teste é opcional e não inicia uma sessão.',
          ],
        ),
      },
    ),
    'app-library': (
      title: 'Gerencie a Biblioteca',
      sections: {
        'audio-files': (
          title: 'Adicione áudio que você já tem',
          paragraphs: [
            'Use Adicionar WAV, FLAC ou MP3 para copiar um arquivo para a Biblioteca do app. Abrir áudio para recortar permite criar um trecho sem guardar o arquivo original inteiro na Biblioteca.',
            'Use seu áudio em uma mixagem ou linha do tempo em Criar. Para guardar uma cópia completa dos dados locais de prática, vá a {{settingsTab}} → Backup e restauração do app.',
          ],
        ),
      },
    ),
    'app-trim': (
      title: 'Recorte áudio sem alterar o original',
      sections: {
        'select-a-range': (
          title: 'Escolha e ouça um trecho',
          paragraphs: [
            'Arraste os marcadores de início e fim ou use Horários precisos. Toque no gráfico para mover o cursor de reprodução. Amplie a imagem e arraste na horizontal para percorrê-la sem mover os marcadores de corte.',
            'Use Ouvir seleção antes de salvar. Salve um trecho na Biblioteca ou exporte um WAV para guardar apenas a faixa selecionada. O arquivo original não muda.',
          ],
        ),
      },
    ),
    'app-voices': (
      title: 'Grave e reaproveite áudios falados',
      sections: {
        'voice-takes': (
          title: 'Grave uma vez e reaproveite o que servir',
          paragraphs: [
            'Abra Criar → Gravar um trecho falado para preparar áudio para uma mixagem. Pare a gravação e ouça o rascunho antes de salvar. Descarte-o se preferir gravar outra tomada.',
            'Abra Criar → {{sharedVoice}} para gravar as orientações comuns com antecedência ou retomar de onde parou. Você pode parar a qualquer momento; as tomadas aceitas continuam disponíveis. {{buildPersonalFunction}} também orienta você durante a gravação. As tomadas compartilhadas aceitas podem ser reaproveitadas onde aparece a mesma orientação. O texto específico de cada função fica separado.',
            'Depois de gravar uma tomada guiada, abra {{settingsTab}} opcionais de voz. Reduzir ruído grave e Uniformizar o volume da tomada funcionam separadamente. Ouça a versão escolhida até o final antes de aceitar. O app mantém o original na Biblioteca quando você aceita uma cópia ajustada.',
            'Ao concluir uma Função pessoal compatível criada a partir de um modelo de gravação, o app pode marcar como aprendida a função na qual ela se baseia. Isso também funciona com uma Função pessoal salva completa; não conta como reprodução da gravação oficial.',
          ],
        ),
      },
    ),
    'app-practice': (
      title: 'Use Afirmações e Minha manhã',
      sections: {
        'morning-routine': (
          title: 'Escolha o que quer ter à mão',
          paragraphs: [
            'Abra {{playTab}} → Afirmações para encontrar uma frase, marcá-la como favorita ou criar uma sua. Minha manhã mostra as afirmações e os comandos escolhidos na ordem que você preferir.',
            'Fixe apenas as faixas salvas que quiser em Minha manhã. Cada faixa toca quando você a seleciona. O app não reproduz a lista toda automaticamente. Desafixar não apaga a sessão salva.',
          ],
        ),
      },
    ),
    'app-reminders': (
      title: 'Configure lembretes de prática',
      sections: {
        'reminder-controls': (
          title: 'Escolha quando os lembretes são úteis',
          paragraphs: [
            'No Android, abra {{settingsTab}} → Lembretes de prática. Ative apenas os lembretes que quiser e permita as notificações se o Android pedir. Use os controles de horário para definir quando eles podem chegar.',
            'Um lembrete não inicia a reprodução de áudio. Desative os lembretes que não quiser mais. Os ajustes e horários ficam no dispositivo.',
          ],
        ),
        'bedtime-cues': (
          title: 'Use um aviso suave no horário de dormir',
          paragraphs: [
            'No Android, abra {{settingsTab}} → Lembretes de prática → Sinais noturnos. Ative-os só se quiser receber notificações no período escolhido. Defina um intervalo, um máximo por noite e escolha Carrilhão suave ou Sino suave. Use Ouvir tom de teste primeiro.',
            'Você pode combinar o tom com uma verificação, como Totem pessoal. O primeiro aviso só pode chegar após um intervalo inteiro desde o início do período. O Android pode atrasar ou pular o aviso. O volume das notificações e o modo Não perturbe continuam valendo. O período segue o relógio e não detecta o sono nem a fase REM.',
            'Para interromper os avisos futuros, desative Sinais noturnos e salve. Eles são independentes das Verificações de realidade diurnas e do tom de sonho avulso.',
          ],
        ),
      },
    ),
    'app-reality': (
      title: 'Pratique uma verificação de realidade',
      sections: {
        'reminder-practice': (
          title: 'Escolha uma verificação e faça de verdade',
          paragraphs: [
            'Uma verificação de realidade é uma pausa curta para pensar se você pode estar sonhando. Pare, observe ao redor e faça uma verificação em vez de apenas dispensar o lembrete.',
            'Por exemplo, leia uma linha curta, desvie o olhar e leia de novo. Ou pense em como chegou ao lugar onde está. Faça isso apenas quando for seguro parar.',
            'No Android, abra {{playTab}} → {{realityChecks}} → Escolher verificação e lembretes. Escolha o tipo de verificação, leia a prévia da notificação, defina o horário e salve. O lembrete mostra a instrução que você escolheu. As notificações são opcionais. Os cartões de prática funcionam sem elas.',
          ],
        ),
        'check-combinations': (
          title: 'Combine verificações em um só lembrete',
          paragraphs: [
            'No Android, acesse {{playTab}} → {{realityChecks}} → Escolher verificação e lembretes. Escolha várias verificações para mostrar juntas ou sorteie duas ou três por lembrete entre as selecionadas. Expanda a notificação para ver a lista.',
            'Use Adicionar verificação personalizada para escrever um nome e uma instrução e depois salve os lembretes. O texto fica neste dispositivo. Se o Android ocultar os detalhes na tela bloqueada, aparecerá apenas Verificação de realidade.',
          ],
        ),
        'odd-moments': (
          title: 'Use momentos estranhos como sinal',
          paragraphs: [
            'Quando algo parecer fora do normal, pare e faça uma verificação mesmo se tiver certeza de que está acordado. O lembrete é mais uma oportunidade de praticar. A ideia é lembrar sem depender dele. Observe se o resultado é inesperado, em vez de supor que uma única verificação prova algo.',
          ],
        ),
        'mental-flight': (
          title: 'Um telhado como sinal mental',
          paragraphs: [
            'Quando notar um telhado ou teto, fique no chão e imagine que flutua até ele. É só um exercício mental: não pule, não suba nem se aproxime de uma beirada. Repetir pode ajudar você a lembrar da mesma verificação em um sonho.',
          ],
        ),
        'nightmares': (
          title: 'Quando um pesadelo parece familiar',
          paragraphs: [
            'Um pesadelo recorrente ou uma cena impossível pode ser um sinal para perguntar se você está sonhando. Se perceber que é um sonho e se sentir à vontade, tente mudar um pequeno detalhe ou imaginar um lugar mais tranquilo. Você não precisa ficar em uma cena assustadora, e perceber o sonho não garante controlá-lo.',
          ],
        ),
      },
    ),
    'app-session-files': (
      title: 'Escolha como exportar uma sessão',
      sections: {
        'export-types': (
          title: 'Receita, ZIP ou áudio final',
          paragraphs: [
            'Exporte uma receita JSON para guardar as instruções da linha do tempo ou da mixagem. Exporte uma sessão ZIP para levar a receita e os áudios selecionados a outra instalação do app. Confira o que você quer incluir.',
            'Exportar áudio combinado gera um único FLAC para ouvir, não uma sessão editável. Para os ajustes do app e outros dados locais de prática, use Backup e restauração do app.',
          ],
        ),
      },
    ),
    'app-backup': (
      title: 'Faça backup ou restaure os dados do app',
      sections: {
        'safe-restore': (
          title: 'Confira antes de restaurar',
          paragraphs: [
            'Toque em {{backupPrepare}} e confira o que incluir. Selecione {{backupChooseDestination}} antes da preparação. OCF prepara, salva e verifica o arquivo nesse local sem abrir um segundo seletor, depois mostra onde ele foi salvo. Mantenha o arquivo privado, pois ele pode conter seus próprios ajustes e gravações.',
            'No Android, se as notificações estiverem permitidas, um aviso silencioso abre os detalhes do backup verificado mesmo após reiniciar o OCF. O nome do arquivo e o provedor ficam ocultos na tela de bloqueio privada. Uma notificação bloqueada ou desativada não impede salvar.',
            'Escolha {{backupAllPortable}} quando quiser restaurar os itens fixados em {{myMorning}} de um backup completo. Confira o que entrará na Biblioteca antes de confirmar. Se um backup antigo trouxe apenas o áudio, escolha essa gravação de voz em {{recAffirmations}} e salve-a com a opção de fixar em {{myMorning}} ativada.',
          ],
        ),
      },
    ),
    'app-website-backup': (
      title: 'Traga os ajustes do site para o app',
      sections: {
        'website-import': (
          title: 'Importe sem trocar os dados do app',
          paragraphs: [
            'No site, exporte em Preferências → Backup do site. No app, abra {{settingsTab}} → Importar backup do site, escolha o arquivo e revise o conteúdo antes de confirmar.',
            'Isso serve para ajustes e itens salvos no site, não para gravações feitas no app nem áudio de sessões personalizadas. Use Backup e restauração do app para transferir os dados do app.',
          ],
        ),
      },
    ),
  },
};
