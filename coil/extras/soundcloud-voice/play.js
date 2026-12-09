// Coil voice control opens a song as https://soundcloud.com/<artist>/<track>#coil-play.
// Only then: remove the marker and press the track's big Play button once.
(() => {
  if (location.hash !== "#coil-play") return;
  history.replaceState(null, "", location.pathname + location.search);

  const selectors = [
    ".fullHero__playButton .sc-button-play",
    ".fullListenHero .sc-button-play",
    ".listenHero .sc-button-play",
    ".soundTitle__playButton .sc-button-play",
    ".sc-button-play.sc-button-xlarge",
    ".sc-button-play",
  ];
  const started = Date.now();
  const tryPlay = () => {
    for (const s of selectors) {
      const button = document.querySelector(s);
      if (button) {
        if (!button.classList.contains("sc-button-pause")) button.click();
        return;
      }
    }
    if (Date.now() - started < 15000) setTimeout(tryPlay, 300);
  };
  tryPlay();
})();
