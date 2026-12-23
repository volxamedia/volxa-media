# Ad source

`ad.html` draws any moment of the ad, `shot.cjs` saves the frames, `music.py` makes the soundtrack (needs numpy and scipy). `data/` holds the exported maps and models.

1. `npm i three @fontsource/fredoka-one playwright`
2. `node shot.cjs f 0 900` and `python3 music.py`
3. `ffmpeg -framerate 30 -i fr/%04d.jpg -i ad.wav -c:v libx264 -crf 19 -pix_fmt yuv420p -c:a aac SameBrain-Ad.mp4`
