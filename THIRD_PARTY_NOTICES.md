# Third-Party Notices

Kali Linux Mobile bundles the following open-source JavaScript libraries inside
`KaliMobile/terminal.html` so the embedded terminal works offline.

## xterm.js 5.3.0

- Project: https://github.com/xtermjs/xterm.js
- License: MIT
- Copyright: Copyright (c) 2017-2022, The xterm.js authors
- Files: `scripts/vendor/xterm.js`, `scripts/vendor/xterm.css`

## xterm-addon-fit 0.8.0

- Project: https://github.com/xtermjs/xterm.js/tree/master/addons/addon-fit
- License: MIT
- Copyright: Copyright (c) 2018, The xterm.js authors
- File: `scripts/vendor/xterm-addon-fit.js`

## MIT License

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

---

Kali Linux is a trademark of Offensive Security. Kali Linux Mobile is an
independent project and is not affiliated with or endorsed by Offensive
Security or the Kali Linux project. The Kali Mobile Bridge runs on the user's
own Kali Linux installation; this repository does not redistribute Kali Linux
itself. The Dockerfile pulls the official `kalilinux/kali-rolling` image and
installs packages from Kali's public APT repositories at build time.
