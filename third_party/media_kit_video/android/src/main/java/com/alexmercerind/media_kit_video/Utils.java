/**
 * This file is a part of media_kit (https://github.com/media-kit/media-kit).
 * <p>
 * Copyright © 2021 & onwards, Hitesh Kumar Saini <saini123hitesh@gmail.com>.
 * All rights reserved.
 * Use of this source code is governed by MIT license that can be found in the LICENSE file.
 */
package com.alexmercerind.media_kit_video;

import android.os.Build;

import io.flutter.Log;


public abstract class Utils {
    private static final String TAG = "Utils";

    public static boolean isEmulator() {
        try {
            // Trivue : seulement les simulateurs de Google. La liste d'origine
            // prenait aussi de vrais boîtiers qui s'annoncent « generic ».
            return Build.HARDWARE.contains("goldfish")
                    || Build.HARDWARE.contains("ranchu");
        } catch (Throwable e) {
            Log.e(TAG, "isEmulator", e);
        }
        return false;
    }
}
