"""Filme l'écran d'un iPhone simulé : film_simulateur.py <id> <fichier> <secondes>.

Bash fait ignorer l'interruption (SIGINT) aux programmes lancés en arrière-plan,
et c'est la seule façon d'arrêter proprement l'enregistreur : on la rétablit ici.
"""
import signal
import subprocess
import sys
import time

phone, path, seconds = sys.argv[1], sys.argv[2], float(sys.argv[3])
film = subprocess.Popen(
    ["xcrun", "simctl", "io", phone, "recordVideo", "--force", path],
    preexec_fn=lambda: signal.signal(signal.SIGINT, signal.SIG_DFL),
)
time.sleep(seconds)
film.send_signal(signal.SIGINT)
try:
    film.wait(30)
except subprocess.TimeoutExpired:
    film.kill()
