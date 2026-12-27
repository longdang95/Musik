const api = globalThis.browser ?? globalThis.chrome;

const DEFAULT_TITLE = "Open in Musicc";
const UNSUPPORTED_TITLE = "Open a YouTube or YouTube Music video to send it to Musicc";
const WATCH_HOSTS = new Set(["youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com"]);
const VIDEO_URL_PATTERNS = [...[...WATCH_HOSTS].map((host) => `*://${host}/watch*`), "*://youtu.be/*"];

function isSupportedVideoURL(value) {
  let url;
  try {
    url = new URL(value);
  } catch {
    return false;
  }
  if (url.protocol !== "https:" && url.protocol !== "http:") {
    return false;
  }
  const host = url.hostname.toLowerCase();
  if (host === "youtu.be") {
    return url.pathname.length > 1;
  }
  return WATCH_HOSTS.has(host) && url.pathname === "/watch" && Boolean(url.searchParams.get("v"));
}

async function dispatch(link, tab) {
  if (api.runtime.getManifest().permissions?.includes("nativeMessaging")) {
    const response = await api.runtime.sendNativeMessage("com.longdang95.Musik", { url: link });
    return response?.ok === true;
  }
  await (tab?.id !== undefined ? api.tabs.update(tab.id, { url: link }) : api.tabs.create({ url: link }));
  return true;
}

async function flagUnsupported(tab) {
  if (tab?.id === undefined) {
    return;
  }
  await api.action.setBadgeText({ tabId: tab.id, text: "!" });
  await api.action.setTitle({ tabId: tab.id, title: UNSUPPORTED_TITLE });
  setTimeout(() => {
    api.action.setBadgeText({ tabId: tab.id, text: "" }).catch(() => {});
    api.action.setTitle({ tabId: tab.id, title: DEFAULT_TITLE }).catch(() => {});
  }, 3000);
}

async function openInMusik(videoURL, tab, pausePage) {
  if (!isSupportedVideoURL(videoURL)) {
    return flagUnsupported(tab);
  }
  if (pausePage && tab?.id !== undefined) {
    const func = () => document.querySelectorAll("video, audio").forEach((media) => media.pause());
    await api.scripting.executeScript({ target: { tabId: tab.id }, func }).catch(() => {});
  }
  try {
    if (!(await dispatch(`musik://open?url=${encodeURIComponent(videoURL)}`, tab))) {
      await flagUnsupported(tab);
    }
  } catch (error) {
    console.error("Open in Musicc failed", error);
    await flagUnsupported(tab);
  }
}

async function createMenus() {
  await api.contextMenus.removeAll();
  api.contextMenus.create({ id: "open-link-in-musik", title: "Open Link in Musicc", contexts: ["link"], targetUrlPatterns: VIDEO_URL_PATTERNS });
  api.contextMenus.create({ id: "open-page-in-musik", title: DEFAULT_TITLE, contexts: ["page"], documentUrlPatterns: VIDEO_URL_PATTERNS });
}

api.runtime.onInstalled.addListener(createMenus);
api.runtime.onStartup.addListener(createMenus);
api.contextMenus.onClicked.addListener((info, tab) => {
  if (info.menuItemId === "open-link-in-musik" && info.linkUrl) {
    openInMusik(info.linkUrl, tab, false);
  } else if (info.menuItemId === "open-page-in-musik") {
    openInMusik(info.pageUrl ?? tab?.url ?? "", tab, true);
  }
});
api.action.onClicked.addListener((tab) => openInMusik(tab.url ?? "", tab, true));
