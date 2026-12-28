# media_kit_video

Copie de [media_kit_video 2.0.1](https://pub.dev/packages/media_kit_video)
(licence MIT), sans son exemple. L'iPhone change pour l'image dans l'image et
l'envoi à une télé :

- `ios/Classes/plugin/PictureInPicture.swift` et `SmallRenderer.swift` : ajoutés;
- `Casting.swift` : ajouté, AirPlay et recherche des Chromecast;
- `VideoOutput.swift`, `TextureHW.swift` et `MediaKitVideoPlugin.swift` :
  passages marqués « Trivue ».

iOS interdit la puce graphique dès que l'appli est en arrière-plan. L'image est
alors dessinée par le processeur, en petit, jusqu'au retour dans l'appli.

Sur Android, deux passages marqués « Trivue », dans
`android_video_controller/real.dart` et `Utils.java` : un téléphone simulé qui a
la puce vidéo factice de Google décode par le processeur, car elle bloque la
lecture.
