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
            'Al editar un bloque de la línea de tiempo, puedes seguir escribiendo la duración o el tiempo adicional tras el final de la última voz mientras se actualiza la información sobre la duración medida de la base; el campo conserva el foco del teclado y el cursor.',
            'Deja sin nombre un bloque nuevo de la línea de tiempo para asignarle el siguiente número de bloque disponible, o escribe tu propio nombre. Desde la Biblioteca, reemplaza una base de fondo en toda la línea de tiempo de trabajo de una sola vez. Restablece solo la línea de tiempo de trabajo para empezar de nuevo sin borrar sesiones guardadas, bloques reutilizables ni grabaciones.',
            "Activa Recordatorio periódico en un bloque con base sonora, un bloque reutilizable o una aparición concreta, una etapa de Enfoque o Reproducción rápida. Está desactivado inicialmente. Elige Gong, Campanilla o un sonido de la Biblioteca o un archivo de hasta 8 segundos, un intervalo de 1–60 minutos y su nivel. La pausa detiene el reloj; cambiar de posición no repite recordatorios omitidos. Los recordatorios no pueden interferir con el fundido final, temporizador ni sonidos de transición o despertar. Elegir archivo añade este sonido a tu Biblioteca; las configuraciones guardadas conservan su referencia.",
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
            'Usa Añadir WAV, FLAC, MP3 o M4A para copiar un archivo a la Biblioteca de la app. Android y Linux también aceptan OGG compatibles. M4A y OGG se decodifican localmente a WAV y pueden ocupar más espacio. Abrir audio para recortar permite crear un fragmento sin guardar todo el archivo original en la Biblioteca.',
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
            "En iPhone, iPad y Mac, las versiones compatibles también ofrecen Recordatorios de práctica en Ajustes. Permite las notificaciones solo al guardar un horario activado. Las horas diarias, por hora y de acostarse se repiten según el reloj local. Las comprobaciones aleatorias usan una cola limitada de hasta 60 solicitudes; abre OCF regularmente para renovarla. El sistema puede retrasar u omitir alertas. Los clips personalizados de acostarse y los ajustes de alarmas exactas no están disponibles en Apple.",
            "En el paquete de Linux instalado, Guardar crea explícitamente temporizadores locales de usuario de systemd; no se necesita una app de audio residente, privilegios de administrador ni red. Desactiva todos los recordatorios y guarda antes de desinstalar. Se requiere una sesión local de usuario y un servicio de notificaciones del escritorio. Los avisos vencidos se omiten en lugar de reproducirse después de suspender. Los ajustes del escritorio de Linux determinan si funcionan los sonidos y las acciones de notificación.",
            'La entrega de recordatorios en Linux requiere el bus de notificaciones estándar de tu sesión de usuario local de systemd. OCF vincula únicamente su asistente de temporizadores al bus de ejecución de ese usuario; no cambia el entorno del gestor de usuario ni activa la ejecución fuera de sesión. Si el bus estándar no está disponible, no se pueden guardar nuevos horarios. Con el gestor de usuario en ejecución, desactiva todos los recordatorios y guarda para eliminar los temporizadores existentes de OCF.',
            "En las versiones instaladas con Windows Setup que admiten notificaciones nativas, el sistema programa una cola finita de hasta 18 días, más un recordatorio de sueños único dentro de 30 días. Abre OCF regularmente para renovarla. Los ajustes de notificaciones y Concentración del sistema determinan la entrega y el sonido; pueden perderse avisos si el equipo está apagado. Las copias ZIP portátiles no registran notificaciones.",
          ],
        ),
        'bedtime-cues': (
          title: 'Usa un aviso suave a la hora de dormir',
          paragraphs: [
            'En Android, abre {{settingsTab}} → Recordatorios de práctica → Señales nocturnas. Actívalas solo si quieres recibir notificaciones en el horario que elijas. Selecciona un intervalo, un máximo por noche y un tono nocturno. Usa primero Escuchar el tono.',
            'En el selector del tono nocturno de Android, usa Biblioteca para un sonido ambiental o una grabación completa independiente (0,05–8 segundos, hasta 2 MiB), Preajustes para los tonos incluidos o Elegir archivo para un WAV, MP3, FLAC, M4A u OGG compatible. Las tomas de narración aceptadas, las bases Focus y el audio incluido en paquetes no son fuentes válidas de la Biblioteca. OCF conserva el audio de la biblioteca sin cambios y guarda una copia local suave y normalizada. Previsualizar, cancelar o reemplazar no programa un recordatorio; guarda para aplicar. Apple y Linux solo ofrecen los tonos incluidos; Windows usa el sonido del sistema.',
            'Puedes combinar el tono con una comprobación como Tótem personal. El primer aviso no llega antes de que transcurra un intervalo desde el inicio del horario. Android puede retrasarlo u omitirlo. Se respetan el volumen de notificaciones y No molestar. El horario se basa en el reloj, no detecta el sueño ni la fase REM.',
            'Para dejar de recibir avisos, desactiva Señales nocturnas y guarda. Son distintos de las comprobaciones de realidad diurnas y del tono de sueño de una sola vez.',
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
            "En dispositivos Apple, elige tus comprobaciones y horarios en los mismos ajustes de práctica. Las notificaciones solo contienen texto general de práctica; toca una para abrir la página correspondiente. El texto personal de las comprobaciones permanece en OCF, no en la pantalla bloqueada.",
            "Linux también utiliza texto general de práctica. Si el escritorio permite acciones de notificación, toca el aviso para abrir la página de práctica correspondiente; si no, abre OCF manualmente.",
            "En instalaciones compatibles de Windows, tocar una notificación abre la página de práctica correspondiente con tus comprobaciones elegidas. Windows controla el sonido. Los tonos incluidos y personalizados de OCF no se utilizan para las notificaciones de Windows.",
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
            'Ao editar um bloco da linha do tempo, você pode continuar digitando a duração ou o tempo adicional após o fim da última voz enquanto as informações sobre a duração medida da base são atualizadas; o campo mantém o foco do teclado e o cursor.',
            'Deixe um novo bloco da linha do tempo sem nome para receber o próximo número de bloco disponível, ou digite um nome próprio. Na Biblioteca, substitua uma base de fundo em toda a linha do tempo de trabalho de uma só vez. Redefina apenas a linha do tempo de trabalho para recomeçar sem apagar sessões salvas, blocos reutilizáveis ou gravações.',
            "Ative Lembrete periódico em um bloco com base sonora, bloco reutilizável ou ocorrência individual, etapa de Foco ou Reprodução rápida. Vem desativado. Escolha Gongo, Sino ou um som da Biblioteca ou arquivo de até 8 segundos, intervalo de 1–60 minutos e seu nível. A pausa para o relógio; mudar de posição não repete lembretes perdidos. Os lembretes não podem sobrepor a redução final, temporizador ou sons explícitos de transição ou despertar. Escolher arquivo adiciona este som à Biblioteca; as configurações salvas mantêm sua referência.",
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
            'Use Adicionar WAV, FLAC, MP3 ou M4A para copiar um arquivo para a Biblioteca do app. Android e Linux também aceitam OGG compatíveis. M4A e OGG são decodificados localmente em WAV e podem ocupar mais espaço. Abrir áudio para recortar permite criar um trecho sem guardar o arquivo original inteiro na Biblioteca.',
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
            "No iPhone, iPad e Mac, as versões compatíveis também oferecem Lembretes de prática em Configurações. Permita notificações apenas ao salvar um horário ativado. Os horários diários, de hora em hora e de dormir se repetem pelo relógio local. As verificações aleatórias usam uma fila limitada de até 60 solicitações; abra o OCF regularmente para renová-la. O sistema pode atrasar ou pular avisos. Clipes personalizados de dormir e configurações de alarmes exatos não estão disponíveis na Apple.",
            "No pacote Linux instalado, Salvar cria explicitamente temporizadores locais de usuário do systemd; não é necessário um app de áudio residente, privilégios de administrador nem rede. Desative todos os lembretes e salve antes de desinstalar. É necessária uma sessão local de usuário e um serviço de notificações do ambiente de trabalho. Avisos atrasados são ignorados em vez de reproduzidos após a suspensão. As configurações do ambiente de trabalho Linux determinam se os sons e ações de notificações funcionam.",
            'A entrega de lembretes no Linux exige o barramento padrão de notificações da sessão local de usuário do systemd. O OCF vincula somente seu auxiliar de temporizadores ao barramento de execução desse usuário; não altera o ambiente do gerenciador de usuário nem mantém a sessão ativa após a saída. Se o barramento padrão estiver indisponível, não será possível salvar novos horários. Com o gerenciador de usuário em execução, desative todos os lembretes e salve para remover os temporizadores existentes do OCF.',
            "Nas versões instaladas com Windows Setup que oferecem notificações nativas, o sistema agenda uma fila finita de até 18 dias, além de um lembrete único de sonho em até 30 dias. Abra o OCF regularmente para renová-la. As configurações de notificações e Foco do sistema determinam a entrega e o som; avisos podem ser perdidos com o computador desligado. Cópias ZIP portáteis não registram notificações.",
          ],
        ),
        'bedtime-cues': (
          title: 'Use um aviso suave no horário de dormir',
          paragraphs: [
            'No Android, abra {{settingsTab}} → Lembretes de prática → Sinais noturnos. Ative-os só se quiser receber notificações no período escolhido. Defina um intervalo, um máximo por noite e escolha um tom noturno. Use Ouvir o tom primeiro.',
            'No seletor de tom noturno do Android, use Biblioteca para um som ambiente ou uma gravação completa independente (0,05–8 segundos, até 2 MiB), Predefinições para os tons incluídos ou Escolher arquivo para um WAV, MP3, FLAC, M4A ou OGG compatível. Gravações de narração aceitas, bases Focus e áudio de pacotes não são fontes válidas da Biblioteca. O OCF mantém o áudio da Biblioteca intacto e guarda uma cópia local suave e normalizada. Prévia, cancelamento e substituição não agendam lembretes; salve para aplicar. Apple e Linux oferecem apenas os tons incluídos; Windows usa o som do sistema.',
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
            "Nos dispositivos Apple, escolha suas verificações e horários nas mesmas configurações de prática. As notificações contêm apenas texto geral de prática; toque em uma delas para abrir a página correspondente. O texto pessoal das verificações permanece no OCF, não na tela bloqueada.",
            "O Linux também usa texto geral de prática. Quando o ambiente de trabalho aceita ações de notificação, toque para abrir a página de prática correspondente; caso contrário, abra o OCF manualmente.",
            "Nas instalações compatíveis do Windows, tocar uma notificação abre a página de prática correspondente com as verificações escolhidas. O Windows controla o som. Os tons incluídos e personalizados do OCF não são utilizados para notificações do Windows.",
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
  'fr': {
    'app-start': (
      title: "Commencer dans l’application",
      sections: {
        'first-listen': (
          title: "Choisir votre premier enregistrement",
          paragraphs: [
            "Ouvrez {{playTab}} → {{browseOfficial}}. Recherchez {{preparationTitle}}, ouvrez les détails de l’enregistrement et touchez Lire. Commencez par cette séance avant d’apprendre une fonction, sauf indication contraire de son guide.",
            "Ouvrez les détails d’une fonction pour consulter sa description, ses consignes et ses méthodes de pratique. À faire et Favori vous aident à la retrouver. L’écoute complète d’un enregistrement officiel marque cette édition exacte comme apprise, y compris avec la Lecture intelligente. Démarrer, arrêter plus tôt ou ignorer des passages non écoutés ne la marque pas. Vous pouvez aussi la marquer ou la démarquer vous-même.",
            "Avant de lire, utilisez le test stéréo dans {{settingsTab}}, ou le conseil stéréo de Lecture s’il s’affiche encore. Utilisez un casque ou des écouteurs stéréo, gardez un volume confortable et écoutez dans un lieu où vous pouvez prêter attention à l’enregistrement.",
          ],
        ),
      },
    ),
    'app-smart-play': (
      title: "Utiliser la Lecture intelligente dans l’application",
      sections: {
        'choose-guidance': (
          title: "Modifier le guidage d’une séance",
          paragraphs: [
            "Ouvrez {{playTab}} → {{browseOfficial}}, choisissez une séance, puis ouvrez les paramètres de Lecture intelligente dans les détails de l’enregistrement. S’ils n’apparaissent pas, vérifiez l’édition. Seuls les enregistrements compatibles proposent la Lecture intelligente ; {{preparationTitle}} et les anciennes éditions utilisent l’original.",
            "Modifiez une ou plusieurs sections disponibles et touchez Lire avec ces choix. Laissez une section sur Original pour la conserver sans changement. Activez Mémoriser ces choix pour cette séance avant de lire si vous souhaitez que l’application les conserve.",
            "Utiliser comme réglage par défaut de l’application démarre les prochaines séances de Lecture intelligente avec les mêmes choix lorsqu’ils sont disponibles. Les choix enregistrés pour un enregistrement précis sont prioritaires. Consultez ou effacez le réglage par défaut dans {{settingsTab}} → Lecture intelligente par défaut. Cela ne change pas le bouton Lire original et ne télécharge rien automatiquement.",
            "L’application prépare la modification sur votre appareil et télécharge l’audio requis lors de la première lecture. Pour entendre l’enregistrement non modifié, revenez aux détails et touchez Lire. Conserver hors ligne sauvegarde l’enregistrement original, non une modification complète de Lecture intelligente.",
          ],
        ),
        'website-choices': (
          title: "Utiliser les choix enregistrés sur le site",
          paragraphs: [
            "Dans l’application, ouvrez {{settingsTab}} → Importer une sauvegarde du site et vérifiez le fichier avant l’importation. Dans l’écran de Lecture intelligente de l’enregistrement correspondant, choisissez Utiliser les choix importés pour cette séance ou Utiliser le réglage par défaut du site importé, si ces options sont affichées. Vérifiez les choix, puis touchez Lire avec ces choix.",
          ],
        ),
      },
    ),
    'app-offline': (
      title: "Conserver un enregistrement pour l’écoute hors ligne",
      sections: {
        'keep-offline': (
          title: "Enregistrer un enregistrement original",
          paragraphs: [
            "Avec une connexion, ouvrez les détails de l’enregistrement et touchez Conserver hors ligne. Lorsque l’application confirme l’enregistrement, utilisez Lire. Lire la dernière édition dans la liste est un démarrage rapide, non une demande de copie permanente.",
            "Vous pouvez quitter l’écran pendant la sauvegarde. Sur Android, développez la notification de téléchargement pour voir les fichiers actifs et leur progression si les notifications sont activées. Si Android arrête l’application ou si la connexion est interrompue, rouvrez le même enregistrement et réessayez. L’application réutilise les fichiers vérifiés et reprend les téléchargements partiels si le serveur le permet.",
            "La Bibliothèque contient l’audio que vous ajoutez ou enregistrez. Conserver hors ligne ne crée pas de copie modifiable et ne télécharge pas une édition entière.",
          ],
        ),
        'offline-edition': (
          title: "Télécharger une édition",
          paragraphs: [
            "Ouvrez {{playTab}} → {{browseOfficial}} → Éditions hors ligne. Choisissez un format d’enregistrement. Conservez les fonds Focus partagés si vous souhaitez créer des séances personnalisées hors ligne, ou désactivez-les pour un téléchargement plus petit destiné à la lecture seule. La Lecture intelligente est facultative.",
            "Vous pouvez quitter l’écran puis revenir au même téléchargement en cours. Pour l’arrêter momentanément, touchez Mettre le téléchargement en pause. Rouvrez la même édition et le même format et choisissez Reprendre ou réparer l’édition ; OCF conserve les fichiers déjà vérifiés.",
            "Choisissez une autre édition ou un autre format et touchez Mettre le téléchargement en file pour attendre après la demande actuelle. Résolvez toute erreur et réessayez la demande actuelle avant que la file ne continue. Le redémarrage d’OCF efface les demandes en attente, mais conserve les fichiers vérifiés et le point de reprise de l’édition en cours.",
          ],
        ),
      },
    ),
    'app-create': (
      title: "Créer une séance personnalisée",
      sections: {
        'timeline': (
          title: "Créer un mixage ou une chronologie",
          paragraphs: [
            "Ouvrez Créer → Créer un mixage personnalisé pour superposer des pistes audio, ou Créer → Créer une chronologie de séance pour ordonner les blocs. Ajoutez votre propre audio depuis la Bibliothèque ou choisissez un fond Focus officiel dans un bloc modifiable. Dans un mixage personnalisé, choisissez un bruit, la pluie ou le bruit des vagues dans Son de fond et ajustez son niveau propre sans remplacer les trois autres couches.",
            "Certains détails d’enregistrements officiels proposent Créer une copie modifiable. Cette option ouvre un modèle personnalisé distinct ; l’enregistrement original reste inchangé. Pour des modifications ponctuelles du guidage d’un enregistrement compatible, utilisez les paramètres de Lecture intelligente.",
            'Lorsque vous modifiez un bloc de chronologie, vous pouvez continuer à saisir sa durée ou le temps supplémentaire après la fin de la dernière voix pendant la mise à jour des informations sur la durée mesurée du fond sonore ; le champ conserve le focus clavier et le curseur.',
            "Laissez un nouveau bloc de chronologie sans nom pour lui attribuer le prochain numéro de bloc disponible, ou saisissez votre propre nom. Depuis la Bibliothèque, remplacez un fond sonore dans toute la chronologie en cours en une seule étape. Réinitialisez uniquement la chronologie de travail pour recommencer sans supprimer les séances enregistrées, les blocs réutilisables ni les enregistrements.",
            "Activez Rappel périodique dans un bloc avec fond sonore, un bloc réutilisable ou une occurrence, une étape Focus ou la Lecture rapide. Il est désactivé par défaut. Choisissez Gong, Carillon ou un son de la bibliothèque ou un fichier de 8 secondes maximum, un intervalle de 1 à 60 minutes et son niveau. La pause arrête le compteur ; un déplacement ne rejoue pas les rappels manqués. Les rappels ne chevauchent pas le fondu final, la minuterie ni un son explicite de transition ou de réveil. Choisir un fichier ajoute ce son à votre bibliothèque ; les configurations enregistrées conservent sa référence.",
          ],
        ),
      },
    ),
    'app-player': (
      title: "Lecture et minuteries",
      sections: {
        'transport': (
          title: "Contrôler l’audio en cours",
          paragraphs: [
            "Lecture en cours affiche l’audio actuel. Pause conserve votre position ; Reprendre poursuit la lecture. Arrêter termine la séance. Si un enregistrement dispose d’une chronologie unique navigable, faites glisser le curseur de position pour vous déplacer dans celle-ci.",
            "Dans Créer → Lire un audio local ou un son de fond, choisissez un enregistrement ou un bruit stéréo, de la pluie ou des vagues et définissez une minuterie de sommeil avant de commencer. La minuterie en pause ne décompte pas le temps ; elle reprend après Reprendre. Le mini-lecteur garde les commandes de base accessibles pendant la navigation.",
          ],
        ),
        'visualizer': (
          title: "Utiliser le Visualiseur facultatif",
          paragraphs: [
            "Si votre version affiche Visualiseur dans Lecture en cours, vous pouvez l’ouvrir pendant la lecture de n’importe quel audio. Les effets visuels sont facultatifs. Avant la première utilisation, lisez l’avertissement concernant les flashs et les mouvements, puis choisissez de démarrer ou non. Fermer le Visualiseur laisse l’audio en cours de lecture.",
            "Après votre choix de démarrer, Original MilkDrop se télécharge une seule fois et peut être utilisé hors ligne lorsque le pack est prêt. Choisissez un préréglage ou définissez un intervalle de rotation dans la galerie. Touchez le visuel en plein écran pour réafficher les commandes, ou revenez en arrière pour retourner à Lecture en cours.",
            "Lorsque Source visuelle est disponible, Audio suit le signal de lecture. Signal indépendant anime MilkDrop sans suivre l’audio, tandis que Flux fluide utilise sa propre animation. Référence de profil Focus est une référence lente sélectionnée manuellement, non synchronisée en phase avec le fond sonore. Stéréo mesurée est expérimentale : elle suit automatiquement une paire fiable ou permet de choisir une couche mesurée si plusieurs paires distinctes sont disponibles. Lorsqu’aucune couche sélectionnée fiable n’est présente, elle utilise un mouvement visuel indépendant identifié comme tel. Ces choix affectent uniquement les visuels, pas l’audio.",
          ],
        ),
      },
    ),
    'app-stereo': (
      title: "Vérifier vos écouteurs",
      sections: {
        'left-right': (
          title: "Tester les deux canaux avant l’écoute",
          paragraphs: [
            "Utilisez un volume confortable et portez un casque ou des écouteurs stéréo. Touchez Écouter le son gauche, puis Écouter le son droit. Chaque son ne doit être audible que du côté indiqué.",
            "Si les deux côtés émettent chaque son, vérifiez le réglage audio mono de votre appareil. Si les côtés sont inversés, vérifiez comment vous portez vos écouteurs. Le test est facultatif et ne démarre pas de séance d’écoute.",
          ],
        ),
      },
    ),
    'app-library': (
      title: "Gérer votre Bibliothèque",
      sections: {
        'audio-files': (
          title: "Ajouter l’audio que vous possédez déjà",
          paragraphs: [
            "Utilisez Ajouter un fichier WAV, FLAC, MP3 ou M4A pour copier un fichier dans la Bibliothèque de l’application. Android et Linux acceptent aussi les fichiers OGG compatibles. M4A et OGG sont décodés localement en WAV et peuvent occuper plus d’espace. Ouvrir un audio à découper permet de créer un extrait sans conserver la totalité du fichier source dans la Bibliothèque.",
            "Utilisez votre audio dans un mixage ou une chronologie sous Créer. Pour une copie complète de vos données de pratique locales, utilisez {{settingsTab}} → Sauvegarde et restauration de l’application.",
          ],
        ),
      },
    ),
    'app-trim': (
      title: "Découper l’audio sans modifier l’original",
      sections: {
        'select-a-range': (
          title: "Choisir et préécouter une plage",
          paragraphs: [
            "Faites glisser les marqueurs de début et de fin ou utilisez les temps précis. Touchez le graphique pour déplacer la tête de lecture. Zoomez puis faites glisser horizontalement pour vous déplacer sans bouger les marqueurs de coupe.",
            "Utilisez Préécouter la sélection avant d’enregistrer. Enregistrez un extrait dans la Bibliothèque ou exportez un WAV pour ne conserver que la plage sélectionnée. Le fichier original reste inchangé.",
          ],
        ),
      },
    ),
    'app-voices': (
      title: "Enregistrer et réutiliser l’audio parlé",
      sections: {
        'voice-takes': (
          title: "Enregistrer une fois et réutiliser les prises adaptées",
          paragraphs: [
            "Ouvrez Créer → Enregistrer un extrait parlé pour préparer de l’audio destiné à un mixage. Arrêtez et préécoutez votre brouillon avant de l’enregistrer ; rejetez-le si vous souhaitez une autre prise.",
            "Ouvrez Créer → {{sharedVoice}} pour enregistrer les consignes communes à l’avance ou reprendre là où vous vous êtes arrêté. Vous pouvez vous arrêter à tout moment et les prises acceptées restent disponibles. {{buildPersonalFunction}} vous guide également dans les consignes. Les prises partagées acceptées peuvent être réutilisées lorsque la même consigne est proposée. Les formulations propres à chaque fonction restent distinctes.",
            "Après avoir enregistré une prise guidée, ouvrez les {{settingsTab}} de voix facultatifs. La réduction des bruits graves et l’égalisation du volume de la prise agissent séparément. Écoutez la version sélectionnée jusqu’au bout avant de l’accepter. L’application conserve l’original dans la Bibliothèque si vous acceptez une copie ajustée.",
            "Terminer une Fonction personnelle compatible construite à partir d’un modèle d’enregistrement peut marquer la fonction sous-jacente comme apprise. Cela fonctionne aussi pour une Fonction personnelle complète enregistrée ; cela ne compte pas comme lecture d’un enregistrement officiel.",
          ],
        ),
      },
    ),
    'app-practice': (
      title: "Utiliser Affirmations et Mon matin",
      sections: {
        'morning-routine': (
          title: "Choisir ce que vous souhaitez garder à portée de main",
          paragraphs: [
            "Ouvrez {{playTab}} → Affirmations pour trouver une phrase, l’ajouter aux favoris ou créer la vôtre. Mon matin peut afficher les affirmations et les consignes choisies dans l’ordre que vous préférez.",
            "Épinglez uniquement les pistes enregistrées que vous souhaitez dans Mon matin. Chacune se lit lorsque vous la touchez ; l’application ne lit pas automatiquement toute la liste. Désépingler une piste ne supprime pas la séance enregistrée.",
          ],
        ),
      },
    ),
    'app-reminders': (
      title: "Configurer les rappels de pratique",
      sections: {
        'reminder-controls': (
          title: "Choisir quand les rappels sont utiles",
          paragraphs: [
            "Sur Android, ouvrez {{settingsTab}} → Rappels de pratique. Activez uniquement les rappels souhaités et autorisez les notifications si Android le demande. Utilisez les commandes de planification pour définir les moments de réception possibles.",
            "Un rappel ne démarre pas l’audio. Désactivez un rappel dont vous ne voulez plus. Les réglages et les horaires restent locaux.",
            "Sur iPhone, iPad et Mac, les versions compatibles proposent également les rappels de pratique dans les paramètres. Autorisez les notifications uniquement lorsque vous enregistrez un horaire activé. Les horaires quotidiens, horaires et du coucher se répètent selon l’horloge locale. Les tests aléatoires utilisent une file limitée à 60 demandes ; ouvrez OCF régulièrement pour la renouveler. Le système peut retarder ou ignorer des alertes. Les extraits personnalisés du coucher et les réglages d’alarme exacte ne sont pas disponibles sur Apple.",
            "Dans le paquet Linux installé, Enregistrer crée explicitement des minuteurs locaux systemd de l’utilisateur ; aucune application audio résidente, aucun privilège administrateur ni réseau ne sont nécessaires. Désactivez tous les rappels et enregistrez avant la désinstallation. Une session utilisateur locale et un service de notifications du bureau sont nécessaires. Les signaux échus sont ignorés plutôt que rejoués après la veille. Les réglages du bureau Linux déterminent si les sons et actions des notifications fonctionnent.",
            'La livraison des rappels sous Linux nécessite le bus de notifications standard de votre session utilisateur systemd locale. OCF lie uniquement son propre assistant de minuteurs au bus d’exécution de cet utilisateur ; il ne modifie pas l’environnement du gestionnaire utilisateur et n’active pas la persistance hors session. Si le bus standard est indisponible, les nouveaux horaires ne peuvent pas être enregistrés. Lorsque le gestionnaire utilisateur fonctionne, désactivez tous les rappels et enregistrez pour supprimer les minuteurs OCF existants.',
            "Dans les versions installées avec Windows Setup qui prennent en charge les notifications natives, le système programme une file limitée à 18 jours, plus un rappel de rêve unique dans les 30 jours. Ouvrez OCF régulièrement pour la renouveler. Les réglages de notifications et de concentration du système déterminent la livraison et le son ; des alertes peuvent être manquées si l’ordinateur est éteint. Les copies ZIP portables n’enregistrent pas de notifications.",
          ],
        ),
        'bedtime-cues': (
          title:
              "Utiliser une consigne sonore douce pendant une plage de coucher",
          paragraphs: [
            "Sur Android, ouvrez {{settingsTab}} → Rappels de pratique → Signaux du coucher. Activez-les uniquement si vous souhaitez recevoir des notifications pendant la plage choisie. Choisissez un intervalle, un maximum par nuit et une tonalité du coucher. Utilisez d’abord Écouter un aperçu du son.",
            'Dans le sélecteur de tonalité du coucher sous Android, utilisez Bibliothèque pour un son d’ambiance ou un enregistrement complet autonome (0,05–8 secondes, jusqu’à 2 Mio), Préréglages pour les tonalités incluses ou Choisir un fichier pour un WAV, MP3, FLAC, M4A ou OGG compatible. Les prises de narration acceptées, les fonds Focus et les fichiers audio de paquets ne sont pas des sources admissibles de la Bibliothèque. OCF conserve l’audio de la Bibliothèque intact et enregistre une copie locale douce et normalisée. Préécouter, annuler ou remplacer ne programme pas de rappel ; enregistrez pour appliquer. Apple et Linux proposent uniquement les tonalités incluses ; Windows utilise le son du système.',
            "Vous pouvez associer le son à un test comme le Totem personnel. Le premier signal ne survient pas avant un intervalle complet après l’ouverture de la plage. Android peut le retarder ou l’ignorer ; le volume des notifications et Ne pas déranger continuent de s’appliquer. Il s’agit d’une plage horaire, non d’une détection du sommeil ou du sommeil paradoxal.",
            "Pour arrêter les futurs signaux, désactivez Signaux du coucher et enregistrez. Cette fonction est distincte des tests de réalité diurnes et du son de rêve ponctuel.",
          ],
        ),
      },
    ),
    'app-reality': (
      title: "Pratiquer un test de réalité",
      sections: {
        'reminder-practice': (
          title: "Choisir un test et le faire réellement",
          paragraphs: [
            "Un test de réalité est une courte pause pour envisager que vous pourriez rêver. Arrêtez-vous, observez votre environnement et faites un test plutôt que de simplement ignorer le rappel.",
            "Par exemple, lisez une courte ligne, détournez le regard puis relisez-la ; ou réfléchissez à la manière dont vous êtes arrivé là où vous êtes. Faites-le uniquement lorsqu’il est possible de faire une pause sans danger.",
            "Sur Android, ouvrez {{playTab}} → {{realityChecks}} → Choisir le test et les rappels. Sélectionnez un type de test, lisez l’aperçu de notification, puis définissez l’horaire et enregistrez. Le rappel affichera l’instruction choisie. Les notifications sont facultatives ; les fiches de pratique fonctionnent sans elles.",
            "Sur les appareils Apple, choisissez vos tests et horaires dans les mêmes paramètres de pratique. Les notifications contiennent uniquement du texte de pratique général ; touchez-en une pour ouvrir la page correspondante. Le texte personnel des tests reste dans OCF, pas sur l’écran verrouillé.",
            "Linux utilise également du texte de pratique général. Si le bureau prend en charge les actions de notification, touchez le rappel pour ouvrir la page correspondante ; sinon, ouvrez OCF manuellement.",
            "Dans les installations Windows compatibles, toucher une notification ouvre la page de pratique correspondante avec les tests choisis. Windows contrôle le son. Les tons inclus et personnalisés d’OCF ne sont pas utilisés pour les notifications Windows.",
          ],
        ),
        'check-combinations': (
          title: "Combiner plusieurs tests dans un rappel",
          paragraphs: [
            "Sur Android, ouvrez {{playTab}} → {{realityChecks}} → Choisir le test et les rappels. Sélectionnez plusieurs tests à afficher ensemble, ou tirez au hasard deux ou trois tests de votre sélection pour chaque rappel. Développez la notification pour voir la liste.",
            "Utilisez Ajouter un test personnalisé pour rédiger votre propre nom et instruction, puis enregistrez vos rappels. Le texte reste sur cet appareil. Si Android masque les détails de notification sur votre écran verrouillé, seul Test de réalité s’affiche.",
          ],
        ),
        'odd-moments': (
          title: "Faire des moments inhabituels un signal",
          paragraphs: [
            "Lorsque quelque chose vous semble étrange, faites une pause et un test, même si vous êtes sûr d’être éveillé. Un rappel est une autre occasion de pratiquer ; le but est de vous rappeler le test sans lui. Recherchez un résultat inattendu plutôt que de supposer qu’un seul test prouve quoi que ce soit.",
          ],
        ),
        'mental-flight': (
          title: "Un toit comme signal mental",
          paragraphs: [
            "Lorsque vous remarquez un toit ou un plafond, restez au sol et imaginez flotter vers lui. Ce n’est qu’un exercice mental : ne sautez pas, ne grimpez pas et ne vous approchez pas d’un bord. Répéter cet exercice peut vous aider à vous souvenir du même test dans un rêve.",
          ],
        ),
        'nightmares': (
          title: "Lorsqu’un cauchemar semble familier",
          paragraphs: [
            "Un cauchemar récurrent ou une scène impossible peut vous inviter à vous demander si vous rêvez. Si vous devenez lucide et vous sentez prêt, essayez de changer un petit détail ou d’imaginer un lieu plus calme. Vous n’avez pas à rester dans une scène effrayante et le fait de vous en apercevoir ne garantit pas le contrôle.",
          ],
        ),
      },
    ),
    'app-session-files': (
      title: "Choisir le bon export de séance",
      sections: {
        'export-types': (
          title: "Recette, ZIP ou audio final",
          paragraphs: [
            "Exportez la recette JSON pour les instructions de la chronologie ou du mixage. Exportez la séance en ZIP pour transférer la recette et l’audio sélectionné vers une autre copie de l’application. Vérifiez ce que vous incluez.",
            "Exporter l’audio combiné produit un unique FLAC pour l’écoute, non une séance modifiable. Pour les réglages de l’application et les autres données de pratique locales, utilisez plutôt Sauvegarde et restauration de l’application.",
          ],
        ),
      },
    ),
    'app-backup': (
      title: "Sauvegarder ou restaurer les données de l’application",
      sections: {
        'safe-restore': (
          title: "Vérifier avant de restaurer",
          paragraphs: [
            "Touchez {{backupPrepare}} et vérifiez les éléments à inclure. Sélectionnez {{backupChooseDestination}} avant la préparation. OCF prépare, enregistre et vérifie le fichier à cet emplacement sans ouvrir un second sélecteur, puis vous indique où il a été enregistré. Gardez le fichier privé, car il peut contenir vos propres réglages et enregistrements.",
            "Sur Android, si les notifications sont autorisées, une notification silencieuse de fin ouvre les détails de la sauvegarde vérifiée, même après le redémarrage d’OCF. Le nom du fichier et le fournisseur restent masqués sur un écran de verrouillage privé. Une notification bloquée ou désactivée n’empêche pas l’enregistrement.",
            "Choisissez {{backupAllPortable}} pour restaurer les éléments épinglés dans {{myMorning}} à partir d’une sauvegarde complète. Vérifiez ce qui entrera dans la Bibliothèque avant de confirmer. Si une sauvegarde ancienne a restauré uniquement l’audio, choisissez cet enregistrement vocal dans {{recAffirmations}} et enregistrez-le avec l’épinglage dans {{myMorning}} activé.",
          ],
        ),
      },
    ),
    'app-website-backup': (
      title: "Transférer les réglages du site vers l’application",
      sections: {
        'website-import': (
          title: "Importer sans remplacer les données de l’application",
          paragraphs: [
            "Exportez depuis Préférences → Sauvegarde du site sur le site web. Dans l’application, ouvrez {{settingsTab}} → Importer une sauvegarde du site, choisissez le fichier et vérifiez son contenu avant de confirmer.",
            "Cette fonction concerne les réglages du site et les éléments enregistrés, non les enregistrements natifs ni l’audio de séances personnalisées. Utilisez Sauvegarde et restauration de l’application pour transférer les données de l’application.",
          ],
        ),
      },
    ),
  },
};
