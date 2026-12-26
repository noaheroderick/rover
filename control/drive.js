"use strict";

const connect = document.querySelector("#connect");
const speed = document.querySelector("#speed");
const power = document.querySelector("#power");
const stop = document.querySelector("#stop");
const status = document.querySelector("#status");
const directions = [...document.querySelectorAll("[data-move]")];
const keys = {
  KeyW: "forward", ArrowUp: "forward", KeyS: "reverse", ArrowDown: "reverse",
  KeyA: "left", ArrowLeft: "left", KeyD: "right", ArrowRight: "right",
};

let session = null;
let held = null;
let timer = null;

function showMovement(movement) {
  for (const button of directions) {
    button.classList.toggle("active", button.dataset.move === movement);
  }
}

function setControls(enabled) {
  for (const button of [...directions, stop]) button.disabled = !enabled;
  connect.disabled = enabled;
  connect.textContent = enabled ? "Connected" : "Connect";
}

async function post(path, data, keepalive = false) {
  const response = await fetch(path, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(data),
    signal: keepalive ? undefined : AbortSignal.timeout(320),
    keepalive,
  });
  const result = await response.json();
  if (!response.ok) throw new Error(result.error);
  return result;
}

function disarm(message) {
  const active = session;
  session = null;
  setControls(false);
  release(false);
  status.textContent = message;
  if (active) {
    post("/api/drive", {
      token: active.token, sequence: ++active.sequence, movement: "stop", speed: 0,
    }, true).catch(() => {});
  }
}

function send(movement) {
  if (!session) return;
  const active = session;
  const sequence = ++active.sequence;
  return post("/api/drive", {
    token: active.token, sequence, movement, speed: Number(speed.value),
  }).catch((error) => {
    if (session === active && active.sequence === sequence) {
      disarm(error.message === "Control expired. Connect again."
        ? error.message : "Link lost. Connect again.");
    }
  });
}

function release(notify = true) {
  clearTimeout(timer);
  if (held === null && !notify) return;
  held = null;
  showMovement(null);
  if (notify && session) {
    status.textContent = `${session.mode} · stopped`;
    send("stop");
  }
}

function hold(movement, input) {
  if (!session || held) return;
  const command = { movement, input };
  held = command;
  showMovement(movement);
  status.textContent = `${session.mode} · ${movement}`;
  async function refresh() {
    await send(movement);
    if (held === command) timer = setTimeout(refresh, 100);
  }
  refresh();
}

connect.addEventListener("click", async () => {
  connect.disabled = true;
  status.textContent = "Connecting…";
  try {
    const { token, mode } = await post("/api/connect", {});
    session = { token, mode, sequence: 0 };
    setControls(true);
    status.textContent = `${mode} · stopped`;
  } catch {
    disarm("Controller unavailable. Connect again.");
  }
});

for (const button of directions) {
  button.addEventListener("pointerdown", (event) => {
    if (event.button !== 0 || held || !session) return;
    event.preventDefault();
    button.setPointerCapture(event.pointerId);
    hold(button.dataset.move, event.pointerId);
  });
  for (const eventName of ["pointerup", "pointercancel", "lostpointercapture"]) {
    button.addEventListener(eventName, (event) => {
      if (held?.input === event.pointerId) release();
    });
  }
  button.addEventListener("pointerleave", (event) => {
    if (event.pointerType === "mouse" && held?.input === event.pointerId) release();
  });
}

document.addEventListener("keydown", (event) => {
  if (!session || event.metaKey || event.ctrlKey || event.altKey) return;
  if (event.code === "Space" || event.code === "Escape") {
    event.preventDefault();
    release();
  } else if (keys[event.code] && event.target !== speed) {
    event.preventDefault();
    if (!event.repeat) hold(keys[event.code], event.code);
  }
});
document.addEventListener("keyup", (event) => {
  if (held?.input === event.code) release();
});
stop.addEventListener("click", () => release());
speed.addEventListener("input", () => { power.value = `${speed.value}%`; });
window.addEventListener("blur", () => { if (held) release(); });
window.addEventListener("pagehide", () => disarm("Disconnected"));
document.addEventListener("visibilitychange", () => {
  if (document.hidden && held) release();
});
