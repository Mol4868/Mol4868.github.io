import { firebaseConfig } from "./firebase-config.js";

const authStatus = document.getElementById("firebase-status");

async function startFirebase() {
  if (!firebaseConfig) {
    authStatus.textContent = "Для входа нужен веб-конфиг Firebase-проекта.";
    return;
  }

  const [appSdk, authSdk, firestore] = await Promise.all([
    import("https://www.gstatic.com/firebasejs/13.5.1/firebase-app.js"),
    import("https://www.gstatic.com/firebasejs/13.5.1/firebase-auth.js"),
    import("https://www.gstatic.com/firebasejs/13.5.1/firebase-firestore-lite.js"),
  ]);
  const app = appSdk.initializeApp(firebaseConfig);
  const auth = authSdk.getAuth(app);
  const db = firestore.getFirestore(app);
  const signin = document.getElementById("firebase-signin");
  const authForm = document.getElementById("firebase-auth-form");
  const email = document.getElementById("firebase-email");
  const password = document.getElementById("firebase-password");
  const signout = document.getElementById("firebase-signout");
  const account = document.getElementById("firebase-account");
  const notes = document.getElementById("firestore-notes");
  const fields = document.getElementById("firestore-fields");
  const input = document.getElementById("firestore-text");
  const noteStatus = document.getElementById("firestore-status");
  let generation = 0;
  let busy = false;

  function render(user) {
    signin.hidden = !!user;
    signin.disabled = busy || !!user;
    signout.hidden = !user;
    signout.disabled = busy;
    account.hidden = !user;
    account.textContent = user ? (user.email || user.displayName || user.uid) : "";
    notes.hidden = !user;
    fields.disabled = busy || !user;
  }

  async function run(status, label, action) {
    if (busy) return;
    const request = generation;
    const current = () => request === generation;
    busy = true;
    render(auth.currentUser);
    status.textContent = label;
    try {
      await action(current);
    } catch (error) {
      if (current()) {
        status.textContent = `Ошибка: ${error.code || "операция не выполнена"}`;
      }
    } finally {
      if (current()) {
        busy = false;
        render(auth.currentUser);
      }
    }
  }

  authSdk.onAuthStateChanged(auth, user => {
    generation += 1;
    busy = false;
    input.value = "";
    if (user) password.value = "";
    noteStatus.textContent = "";
    authStatus.textContent = user ? "Вход через Firebase выполнен." : "Войдите, чтобы открыть свою заметку.";
    render(user);
  });

  function bindSignIn(id, provider) {
    document.getElementById(id).addEventListener("click", () => {
      run(authStatus, "Открываю окно входа…", () => authSdk.signInWithPopup(auth, provider));
    });
  }

  authForm.addEventListener("submit", event => {
    event.preventDefault();
    if (auth.currentUser || busy) return;
    const address = email.value.trim();
    const secret = password.value;
    if (event.submitter?.value === "signup") {
      run(authStatus, "Регистрирую аккаунт…", () =>
        authSdk.createUserWithEmailAndPassword(auth, address, secret));
    } else {
      run(authStatus, "Выполняю вход…", () =>
        authSdk.signInWithEmailAndPassword(auth, address, secret));
    }
  });

  bindSignIn("firebase-google", new authSdk.GoogleAuthProvider());
  bindSignIn("firebase-github", new authSdk.GithubAuthProvider());
  signout.addEventListener("click", () => {
    run(authStatus, "Выход…", () => authSdk.signOut(auth));
  });

  document.getElementById("firestore-form").addEventListener("submit", event => {
    event.preventDefault();
    const user = auth.currentUser;
    if (!user) return;
    const text = input.value.trim();
    if (!text || text.length > 1000) {
      noteStatus.textContent = "Введите от 1 до 1000 символов.";
      return;
    }
    run(noteStatus, "Записываю…", async current => {
      await firestore.setDoc(firestore.doc(db, "site_demo_notes", user.uid), { text });
      if (current()) noteStatus.textContent = "Записано в Cloud Firestore.";
    });
  });

  document.getElementById("firestore-read").addEventListener("click", () => {
    const user = auth.currentUser;
    if (!user) return;
    run(noteStatus, "Читаю…", async current => {
      const note = await firestore.getDoc(firestore.doc(db, "site_demo_notes", user.uid));
      if (!current()) return;
      input.value = note.exists() ? note.data().text : "";
      noteStatus.textContent = note.exists() ? "Прочитано из Cloud Firestore." : "Сохранённой заметки пока нет.";
    });
  });
}

startFirebase().catch(error => {
  authStatus.textContent = `Не удалось запустить Firebase: ${error.code || "проверьте доступность Firebase SDK"}`;
});
