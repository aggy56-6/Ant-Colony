# Pictures

Icons in the interface are small 3D models built in code. On phones Roblox draws such models in few pixels, so phones and tablets show images of the same models instead. Computers keep the models, which turn towards the pointer.

The images are `assets/pictures/sheet_1.png` to `sheet_12.png`, up to 25 pictures each. Until their ids are filled in, or if a sheet doesn't load, the models are drawn live as before.

## Uploading them

1. In Studio: View > Asset Manager > Images > the import button (arrow), and pick all sheets.
2. Right-click each one > Copy ID to Clipboard. Use the ids from there; an id from the "Decals" page on the website is a different one and stays blank.
3. Put them in `sheets` in `src/shared/Config/Pictures.luau`, in order.

If the game belongs to a group, upload them for the group.

## Making them again

After changing or adding an icon, a building or a queen:

```bash
lune run tools/pictures/export .out/pictures.json
node tools/preview/ui/render.mjs .out/pictures.json .out/fine --clear
python3 tools/pictures/shrink.py .out/fine assets/pictures
```

Everything keeps its place and new things go to the end, so only the sheets that changed need uploading again. If the last sheet is already uploaded, new things start on a new one (add its 0 to `sheets`) and the rest of the old sheet stays empty. `Config/PictureNames`, written by the first command, says what is where. A new thing that is not on a sheet yet is drawn live. Until a changed sheet is uploaded, set its id in `Config/Pictures` to 0, or its old pictures show. `retired:` places are empty or held pictures nothing uses any more; they stay, so the rest of their sheet stays right.

**Sheet 8 has to be uploaded again.** It holds the queens and five Night Market barracks. The copy on Roblox (called sheet_9) lost its transparency, so its pictures had black boxes around them. Its id is 0 for now and phones draw those models live. The file here is fine: 32-bit with clear pixels, and the colours now reach a little into the clear part. To fix it:

1. Import `assets/pictures/sheet_8.png` itself in Studio's Asset Manager, straight from this folder. Don't open, convert or paste it first: a JPG or a screenshot has no clear parts.
2. Check it: put an ImageLabel with the new image on a white background. The queens must stand on white, not on black. If it is black, delete it and import again.
3. Put the new id in place of the 0 in `sheets` in `src/shared/Config/Pictures.luau` (the eighth).

Sheet 9 holds the sixth barracks (Moon Roller) and is uploaded. Sheet 10 holds the Peacock Stage and the Rainbow Falls of the daily rewards and is uploaded. Sheet 11 holds the challenge and trophy icons and is uploaded. Sheet 12 holds the prestige and egg icons and the seven prestige buildings and waits to be uploaded.
