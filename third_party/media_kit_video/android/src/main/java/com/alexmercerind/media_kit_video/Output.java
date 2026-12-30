package com.alexmercerind.media_kit_video;

/** Trivue : là où mpv dessine, une texture de Flutter ou une couche vidéo. */
interface Output {
    void setSurfaceSize(int width, int height);

    void dispose();
}
