import Foundation

/// Runs the best downloaded model that fits this keyboard's memory budget.
/// No Apple model, server, main-app IPC, or network fallback.
enum KeyboardAI {
    static func installedPath(for model: KeyboardModel) -> String? {
        if let url = MoewModelStore.installedURL(for: model) { return url.path }
        if model.id == MoewModelStore.qwen.id {
            return Bundle.main.path(forResource: "Qwen_Qwen3-0.6B-Q4_K_M", ofType: "gguf")
        }
        return nil
    }

    static var unavailableMessage: String? {
        let installed = MoewModelStore.catalog.contains { installedPath(for: $0) != nil }
        return installed ? nil : KeyboardText[.noModel]
    }

    /// Prefer Qwen3 when it fits. Otherwise use SmolLM2. A reported budget of 0
    /// means the check is unavailable (Simulator), so the best installed file is used.
    static func choose(available: UInt64) -> (model: KeyboardModel, path: String)? {
        let ignoreFloor = available == 0
        for model in MoewModelStore.catalog {
            guard ignoreFloor || available >= model.memoryFloor else { continue }
            if let path = installedPath(for: model) { return (model, path) }
        }
        return nil
    }

    static func refusal(available: UInt64) -> String {
        let qwenReady = installedPath(for: MoewModelStore.qwen) != nil
        let smolReady = installedPath(for: MoewModelStore.smol) != nil
        if !qwenReady && !smolReady {
            return KeyboardText[.noModel]
        }
        if qwenReady && !smolReady {
            return KeyboardText[.noMemoryQwen]
        }
        return KeyboardText[.noMemory]
    }

    static func respond(to text: String) async throws -> String {
        let available = QwenRunner.availableMemory()
        guard let choice = choose(available: available) else {
            throw ReplyError.message(refusal(available: available))
        }
        let runner = QwenRunner()
        // A stuck model must never hold the keyboard: stop it after the time limit.
        let timedOut = TimeoutFlag()
        let watchdog = Task {
            try await Task.sleep(nanoseconds: timeLimit)
            timedOut.set()
            runner.cancel()
        }
        defer { watchdog.cancel() }
        let result: String
        do {
            result = try await generate(runner: runner, choice: choice, text: text)
        } catch {
            if timedOut.isSet { throw ReplyError.message(KeyboardText[.tooSlow]) }
            throw error
        }
        if timedOut.isSet || result.isEmpty { throw ReplyError.message(KeyboardText[.tooSlow]) }
        return result
    }
    static let timeLimit: UInt64 = 40_000_000_000

    private final class TimeoutFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var value = false
        func set() { lock.lock(); value = true; lock.unlock() }
        var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
    }

    private static func generate(runner: QwenRunner, choice: (model: KeyboardModel, path: String), text: String) async throws -> String {
        try await withTaskCancellationHandler(operation: {
            try Task.checkCancellation()
            let result: String = try await withCheckedThrowingContinuation { continuation in
                runner.generate(withPath: choice.path, text: text, template: choice.model.template, memoryFloor: choice.model.memoryFloor, contextTokens: choice.model.contextTokens) { reply, error in
                    if let error { continuation.resume(throwing: error) }
                    else { continuation.resume(returning: reply ?? "") }
                }
            }
            try Task.checkCancellation()
            return result.trimmingCharacters(in: .whitespacesAndNewlines)
        }, onCancel: { runner.cancel() })
    }
    enum ReplyError: LocalizedError {
        case message(String)
        var errorDescription: String? {
            switch self {
            case .message(let text): return text
            }
        }
    }
}

/// Keyboard text in the languages the app speaks. Follows the app's language.
enum KeyboardText {
    enum Key: String { case ask, options, insert, clear, stop, hint, needText, thinking, ready, noModel, tooSlow, noMemory, noMemoryQwen }
    private static let table: [String: [Key: String]] = [
        "en": [
            .ask: "Ask Moew · offline",
            .options: "Options",
            .insert: "Insert reply",
            .clear: "Clear",
            .stop: "Stop",
            .hint: "Type or select up to 300 characters, then tap Ask Moew. The reply stays here until you insert it.",
            .needText: "Type a question or select text first. This app may not expose text to keyboards.",
            .thinking: "Moew is thinking on your iPhone…",
            .ready: "Moew's reply is ready",
            .noModel: "Open WindowMoew and download SmolLM2 or Qwen3 before using Ask Moew.",
            .tooSlow: "Moew took too long. Try a shorter question.",
            .noMemory: "iOS is not giving this keyboard enough memory to run a model. Typing still works.",
            .noMemoryQwen: "iOS is not giving this keyboard enough memory for Qwen3. Download SmolLM2 (88 MB) in WindowMoew, then try again. Typing still works.",
        ],
        "zh": [
            .ask: "问 Moew · 离线",
            .options: "选项",
            .insert: "插入回复",
            .clear: "清除",
            .stop: "停止",
            .hint: "输入或选中最多 300 个字，然后点“问 Moew”。回复会留在这里，直到你插入。",
            .needText: "请先输入问题或选中文字。这个 App 可能不向键盘提供文字。",
            .thinking: "Moew 正在你的 iPhone 上思考…",
            .ready: "Moew 的回复好了",
            .noModel: "请先打开 WindowMoew 下载 SmolLM2 或 Qwen3，再使用“问 Moew”。",
            .tooSlow: "Moew 想太久了。试试短一点的问题。",
            .noMemory: "iOS 没给键盘足够内存运行模型。打字不受影响。",
            .noMemoryQwen: "iOS 没给键盘足够内存运行 Qwen3。请在 WindowMoew 下载 SmolLM2（88 MB）后再试。打字不受影响。",
        ],
        "zh_Hant": [
            .ask: "問 Moew · 離線",
            .options: "選項",
            .insert: "插入回覆",
            .clear: "清除",
            .stop: "停止",
            .hint: "輸入或選取最多 300 個字，然後點「問 Moew」。回覆會留在這裡，直到你插入。",
            .needText: "請先輸入問題或選取文字。這個 App 可能不提供文字給鍵盤。",
            .thinking: "Moew 正在你的 iPhone 上思考…",
            .ready: "Moew 的回覆好了",
            .noModel: "請先打開 WindowMoew 下載 SmolLM2 或 Qwen3，再使用「問 Moew」。",
            .tooSlow: "Moew 想太久了。試試短一點的問題。",
            .noMemory: "iOS 沒給鍵盤足夠記憶體執行模型。打字不受影響。",
            .noMemoryQwen: "iOS 沒給鍵盤足夠記憶體執行 Qwen3。請在 WindowMoew 下載 SmolLM2（88 MB）後再試。打字不受影響。",
        ],
        "ja": [
            .ask: "Moew に聞く · オフライン",
            .options: "オプション",
            .insert: "返事を挿入",
            .clear: "クリア",
            .stop: "停止",
            .hint: "300 文字まで入力か選択して「Moew に聞く」をタップ。返事は挿入するまでここに残ります。",
            .needText: "まず質問を入力するか、文字を選択してください。このアプリはキーボードに文字を渡さないことがあります。",
            .thinking: "Moew が iPhone の上で考え中…",
            .ready: "Moew の返事ができました",
            .noModel: "「Moew に聞く」の前に WindowMoew を開いて SmolLM2 か Qwen3 をダウンロードしてください。",
            .tooSlow: "Moew が考えすぎました。短い質問で試してください。",
            .noMemory: "iOS がこのキーボードにモデル分のメモリをくれません。入力はそのまま使えます。",
            .noMemoryQwen: "iOS がこのキーボードに Qwen3 分のメモリをくれません。WindowMoew で SmolLM2（88 MB）をダウンロードしてもう一度どうぞ。入力はそのまま使えます。",
        ],
        "ko": [
            .ask: "Moew에게 묻기 · 오프라인",
            .options: "옵션",
            .insert: "답장 넣기",
            .clear: "지우기",
            .stop: "중지",
            .hint: "300자까지 입력하거나 선택한 뒤 Moew에게 묻기를 탭하세요. 넣을 때까지 답장이 여기 있어요.",
            .needText: "먼저 질문을 입력하거나 텍스트를 선택하세요. 이 앱은 키보드에 텍스트를 주지 않을 수 있어요.",
            .thinking: "Moew가 iPhone에서 생각 중…",
            .ready: "Moew의 답장이 준비됐어요",
            .noModel: "Moew에게 묻기 전에 WindowMoew에서 SmolLM2나 Qwen3를 다운로드하세요.",
            .tooSlow: "Moew가 너무 오래 생각했어요. 더 짧게 물어보세요.",
            .noMemory: "iOS가 이 키보드에 모델을 돌릴 메모리를 주지 않아요. 타이핑은 그대로 돼요.",
            .noMemoryQwen: "iOS가 이 키보드에 Qwen3용 메모리를 주지 않아요. WindowMoew에서 SmolLM2(88 MB)를 받고 다시 해 보세요. 타이핑은 그대로 돼요.",
        ],
        "es": [
            .ask: "Preguntar a Moew · sin conexión",
            .options: "Opciones",
            .insert: "Insertar respuesta",
            .clear: "Borrar",
            .stop: "Parar",
            .hint: "Escribe o selecciona hasta 300 caracteres y toca Preguntar a Moew. La respuesta queda aquí hasta que la insertes.",
            .needText: "Escribe una pregunta o selecciona texto primero. Esta app puede no compartir texto con teclados.",
            .thinking: "Moew está pensando en tu iPhone…",
            .ready: "La respuesta de Moew está lista",
            .noModel: "Abre WindowMoew y descarga SmolLM2 o Qwen3 antes de usar Preguntar a Moew.",
            .tooSlow: "Moew tardó demasiado. Prueba una pregunta más corta.",
            .noMemory: "iOS no da a este teclado memoria para un modelo. Puedes seguir escribiendo.",
            .noMemoryQwen: "iOS no da a este teclado memoria para Qwen3. Descarga SmolLM2 (88 MB) en WindowMoew y vuelve a intentarlo. Puedes seguir escribiendo.",
        ],
        "pt": [
            .ask: "Perguntar ao Moew · offline",
            .options: "Opções",
            .insert: "Inserir resposta",
            .clear: "Limpar",
            .stop: "Parar",
            .hint: "Escreve ou seleciona até 300 caracteres e toca em Perguntar ao Moew. A resposta fica aqui até a inserires.",
            .needText: "Escreve uma pergunta ou seleciona texto primeiro. Esta app pode não partilhar texto com teclados.",
            .thinking: "O Moew está a pensar no teu iPhone…",
            .ready: "A resposta do Moew está pronta",
            .noModel: "Abre o WindowMoew e transfere o SmolLM2 ou o Qwen3 antes de usar Perguntar ao Moew.",
            .tooSlow: "O Moew demorou demasiado. Experimenta uma pergunta mais curta.",
            .noMemory: "O iOS não dá a este teclado memória para um modelo. Podes continuar a escrever.",
            .noMemoryQwen: "O iOS não dá a este teclado memória para o Qwen3. Transfere o SmolLM2 (88 MB) no WindowMoew e tenta de novo. Podes continuar a escrever.",
        ],
        "pt_BR": [
            .ask: "Perguntar ao Moew · offline",
            .options: "Opções",
            .insert: "Inserir resposta",
            .clear: "Limpar",
            .stop: "Parar",
            .hint: "Digite ou selecione até 300 caracteres e toque em Perguntar ao Moew. A resposta fica aqui até você inserir.",
            .needText: "Digite uma pergunta ou selecione um texto primeiro. Este app pode não compartilhar texto com teclados.",
            .thinking: "O Moew está pensando no seu iPhone…",
            .ready: "A resposta do Moew está pronta",
            .noModel: "Abra o WindowMoew e baixe o SmolLM2 ou o Qwen3 antes de usar Perguntar ao Moew.",
            .tooSlow: "O Moew demorou demais. Tente uma pergunta mais curta.",
            .noMemory: "O iOS não dá a este teclado memória para um modelo. Você ainda pode digitar.",
            .noMemoryQwen: "O iOS não dá a este teclado memória para o Qwen3. Baixe o SmolLM2 (88 MB) no WindowMoew e tente de novo. Você ainda pode digitar.",
        ],
        "fr": [
            .ask: "Demander à Moew · hors ligne",
            .options: "Options",
            .insert: "Insérer la réponse",
            .clear: "Effacer",
            .stop: "Arrêter",
            .hint: "Tape ou sélectionne jusqu'à 300 caractères, puis touche Demander à Moew. La réponse reste ici jusqu'à ce que tu l'insères.",
            .needText: "Tape d'abord une question ou sélectionne du texte. Cette app ne partage peut-être pas son texte avec les claviers.",
            .thinking: "Moew réfléchit sur ton iPhone…",
            .ready: "La réponse de Moew est prête",
            .noModel: "Ouvre WindowMoew et télécharge SmolLM2 ou Qwen3 avant d'utiliser Demander à Moew.",
            .tooSlow: "Moew a mis trop de temps. Essaie une question plus courte.",
            .noMemory: "iOS ne donne pas assez de mémoire à ce clavier pour un modèle. Tu peux toujours taper.",
            .noMemoryQwen: "iOS ne donne pas assez de mémoire à ce clavier pour Qwen3. Télécharge SmolLM2 (88 Mo) dans WindowMoew, puis réessaie. Tu peux toujours taper.",
        ],
        "de": [
            .ask: "Moew fragen · offline",
            .options: "Optionen",
            .insert: "Antwort einfügen",
            .clear: "Löschen",
            .stop: "Stopp",
            .hint: "Tippe oder markiere bis zu 300 Zeichen und tippe dann auf Moew fragen. Die Antwort bleibt hier, bis du sie einfügst.",
            .needText: "Tippe zuerst eine Frage oder markiere Text. Diese App gibt Tastaturen vielleicht keinen Text.",
            .thinking: "Moew denkt auf deinem iPhone nach…",
            .ready: "Moews Antwort ist fertig",
            .noModel: "Öffne WindowMoew und lade SmolLM2 oder Qwen3, bevor du Moew fragen nutzt.",
            .tooSlow: "Moew hat zu lange gebraucht. Versuch eine kürzere Frage.",
            .noMemory: "iOS gibt dieser Tastatur nicht genug Speicher für ein Modell. Tippen geht weiterhin.",
            .noMemoryQwen: "iOS gibt dieser Tastatur nicht genug Speicher für Qwen3. Lade SmolLM2 (88 MB) in WindowMoew und versuch es noch mal. Tippen geht weiterhin.",
        ],
        "ru": [
            .ask: "Спросить Moew · офлайн",
            .options: "Параметры",
            .insert: "Вставить ответ",
            .clear: "Очистить",
            .stop: "Стоп",
            .hint: "Введи или выдели до 300 символов и нажми «Спросить Moew». Ответ останется здесь, пока ты его не вставишь.",
            .needText: "Сначала введи вопрос или выдели текст. Это приложение может не давать текст клавиатурам.",
            .thinking: "Moew думает на твоём iPhone…",
            .ready: "Ответ Moew готов",
            .noModel: "Открой WindowMoew и скачай SmolLM2 или Qwen3, прежде чем спрашивать Moew.",
            .tooSlow: "Moew думал слишком долго. Попробуй вопрос покороче.",
            .noMemory: "iOS не даёт этой клавиатуре памяти для модели. Печатать можно как обычно.",
            .noMemoryQwen: "iOS не даёт этой клавиатуре памяти для Qwen3. Скачай SmolLM2 (88 МБ) в WindowMoew и попробуй снова. Печатать можно как обычно.",
        ],
        "uk": [
            .ask: "Запитати Moew · офлайн",
            .options: "Параметри",
            .insert: "Вставити відповідь",
            .clear: "Очистити",
            .stop: "Стоп",
            .hint: "Введи або виділи до 300 символів і торкнись «Запитати Moew». Відповідь лишиться тут, доки ти її не вставиш.",
            .needText: "Спершу введи питання або виділи текст. Ця програма може не давати текст клавіатурам.",
            .thinking: "Moew думає на твоєму iPhone…",
            .ready: "Відповідь Moew готова",
            .noModel: "Відкрий WindowMoew і завантаж SmolLM2 або Qwen3, перш ніж питати Moew.",
            .tooSlow: "Moew думав надто довго. Спробуй коротше питання.",
            .noMemory: "iOS не дає цій клавіатурі пам'яті для моделі. Друкувати можна як завжди.",
            .noMemoryQwen: "iOS не дає цій клавіатурі пам'яті для Qwen3. Завантаж SmolLM2 (88 МБ) у WindowMoew і спробуй знову. Друкувати можна як завжди.",
        ],
        "be": [
            .ask: "Спытаць Moew · афлайн",
            .options: "Параметры",
            .insert: "Уставіць адказ",
            .clear: "Ачысціць",
            .stop: "Стоп",
            .hint: "Увядзі або вылучы да 300 сімвалаў і націсні «Спытаць Moew». Адказ застанецца тут, пакуль ты яго не ўставіш.",
            .needText: "Спачатку ўвядзі пытанне або вылучы тэкст. Гэта праграма можа не даваць тэкст клавіятурам.",
            .thinking: "Moew думае на тваім iPhone…",
            .ready: "Адказ Moew гатовы",
            .noModel: "Адкрый WindowMoew і спампуй SmolLM2 або Qwen3, перш чым пытацца ў Moew.",
            .tooSlow: "Moew думаў занадта доўга. Паспрабуй карацейшае пытанне.",
            .noMemory: "iOS не дае гэтай клавіятуры памяці для мадэлі. Друкаваць можна як звычайна.",
            .noMemoryQwen: "iOS не дае гэтай клавіятуры памяці для Qwen3. Спампуй SmolLM2 (88 МБ) у WindowMoew і паспрабуй зноў. Друкаваць можна як звычайна.",
        ],
        "pl": [
            .ask: "Zapytaj Moew · offline",
            .options: "Opcje",
            .insert: "Wstaw odpowiedź",
            .clear: "Wyczyść",
            .stop: "Stop",
            .hint: "Wpisz lub zaznacz do 300 znaków i stuknij Zapytaj Moew. Odpowiedź zostanie tu, aż ją wstawisz.",
            .needText: "Najpierw wpisz pytanie lub zaznacz tekst. Ta aplikacja może nie udostępniać tekstu klawiaturom.",
            .thinking: "Moew myśli na twoim iPhonie…",
            .ready: "Odpowiedź Moew jest gotowa",
            .noModel: "Otwórz WindowMoew i pobierz SmolLM2 lub Qwen3, zanim użyjesz Zapytaj Moew.",
            .tooSlow: "Moew myślał za długo. Spróbuj krótszego pytania.",
            .noMemory: "iOS nie daje tej klawiaturze pamięci na model. Pisanie działa dalej.",
            .noMemoryQwen: "iOS nie daje tej klawiaturze pamięci na Qwen3. Pobierz SmolLM2 (88 MB) w WindowMoew i spróbuj ponownie. Pisanie działa dalej.",
        ],
        "id": [
            .ask: "Tanya Moew · offline",
            .options: "Opsi",
            .insert: "Sisipkan jawaban",
            .clear: "Hapus",
            .stop: "Berhenti",
            .hint: "Ketik atau pilih hingga 300 karakter, lalu ketuk Tanya Moew. Jawaban tetap di sini sampai kamu menyisipkannya.",
            .needText: "Ketik pertanyaan atau pilih teks dulu. Aplikasi ini mungkin tidak membagikan teks ke keyboard.",
            .thinking: "Moew sedang berpikir di iPhone-mu…",
            .ready: "Jawaban Moew sudah siap",
            .noModel: "Buka WindowMoew dan unduh SmolLM2 atau Qwen3 sebelum memakai Tanya Moew.",
            .tooSlow: "Moew terlalu lama berpikir. Coba pertanyaan yang lebih pendek.",
            .noMemory: "iOS tidak memberi keyboard ini cukup memori untuk model. Mengetik tetap bisa.",
            .noMemoryQwen: "iOS tidak memberi keyboard ini cukup memori untuk Qwen3. Unduh SmolLM2 (88 MB) di WindowMoew, lalu coba lagi. Mengetik tetap bisa.",
        ],
        "ms": [
            .ask: "Tanya Moew · luar talian",
            .options: "Pilihan",
            .insert: "Sisip jawapan",
            .clear: "Kosongkan",
            .stop: "Henti",
            .hint: "Taip atau pilih sehingga 300 aksara, kemudian ketik Tanya Moew. Jawapan kekal di sini sehingga anda menyisipkannya.",
            .needText: "Taip soalan atau pilih teks dahulu. Aplikasi ini mungkin tidak berkongsi teks dengan papan kekunci.",
            .thinking: "Moew sedang berfikir di iPhone anda…",
            .ready: "Jawapan Moew sudah sedia",
            .noModel: "Buka WindowMoew dan muat turun SmolLM2 atau Qwen3 sebelum guna Tanya Moew.",
            .tooSlow: "Moew terlalu lama berfikir. Cuba soalan yang lebih pendek.",
            .noMemory: "iOS tidak memberi papan kekunci ini cukup memori untuk model. Menaip masih boleh.",
            .noMemoryQwen: "iOS tidak memberi papan kekunci ini cukup memori untuk Qwen3. Muat turun SmolLM2 (88 MB) dalam WindowMoew, kemudian cuba lagi. Menaip masih boleh.",
        ],
        "fa": [
            .ask: "از Moew بپرس · آفلاین",
            .options: "گزینه‌ها",
            .insert: "درج پاسخ",
            .clear: "پاک کردن",
            .stop: "توقف",
            .hint: "تا ۳۰۰ نویسه بنویس یا انتخاب کن و «از Moew بپرس» را بزن. پاسخ تا وقتی درجش کنی اینجا می‌ماند.",
            .needText: "اول سؤالی بنویس یا متنی انتخاب کن. این برنامه شاید متن را به صفحه‌کلید ندهد.",
            .thinking: "Moew روی آیفونت دارد فکر می‌کند…",
            .ready: "پاسخ Moew آماده است",
            .noModel: "پیش از «از Moew بپرس»، WindowMoew را باز کن و SmolLM2 یا Qwen3 را دانلود کن.",
            .tooSlow: "فکر Moew خیلی طول کشید. سؤال کوتاه‌تری امتحان کن.",
            .noMemory: "iOS حافظه کافی برای اجرای مدل به این صفحه‌کلید نمی‌دهد. تایپ همچنان کار می‌کند.",
            .noMemoryQwen: "iOS حافظه کافی برای Qwen3 به این صفحه‌کلید نمی‌دهد. SmolLM2 (۸۸ مگابایت) را در WindowMoew دانلود کن و دوباره امتحان کن. تایپ همچنان کار می‌کند.",
        ],
        "he": [
            .ask: "לשאול את Moew · לא מקוון",
            .options: "אפשרויות",
            .insert: "הוספת התשובה",
            .clear: "ניקוי",
            .stop: "עצירה",
            .hint: "הקלד או בחר עד 300 תווים, ואז הקש על \"לשאול את Moew\". התשובה תישאר כאן עד שתוסיף אותה.",
            .needText: "הקלד שאלה או בחר טקסט קודם. ייתכן שהאפליקציה לא חושפת טקסט למקלדות.",
            .thinking: "Moew חושב על ה-iPhone שלך…",
            .ready: "התשובה של Moew מוכנה",
            .noModel: "פתח את WindowMoew והורד את SmolLM2 או Qwen3 לפני השימוש ב\"לשאול את Moew\".",
            .tooSlow: "ל-Moew לקח יותר מדי זמן. נסה שאלה קצרה יותר.",
            .noMemory: "iOS לא נותן למקלדת הזו מספיק זיכרון להפעלת מודל. ההקלדה עדיין עובדת.",
            .noMemoryQwen: "iOS לא נותן למקלדת הזו מספיק זיכרון ל-Qwen3. הורד את SmolLM2 (88 MB) ב-WindowMoew ונסה שוב. ההקלדה עדיין עובדת.",
        ],
    ]
    /// The language picked in the WindowMoew app (shared through the app group),
    /// or else the iPhone's language.
    static var language: String {
        if let picked = UserDefaults(suiteName: MoewModelStore.appGroup)?.string(forKey: MoewModelStore.languageKey),
           table[picked] != nil {
            return picked
        }
        for tag in Locale.preferredLanguages {
            let parts = tag.lowercased().split(separator: "-").map(String.init)
            guard let base = parts.first else { continue }
            if base == "zh" {
                return parts.contains(where: { ["hant", "tw", "hk", "mo"].contains($0) }) ? "zh_Hant" : "zh"
            }
            if base == "pt" { return parts.contains("br") ? "pt_BR" : "pt" }
            let code = ["iw": "he", "in": "id"][base] ?? base
            if table[code] != nil { return code }
        }
        return "en"
    }
    static subscript(_ key: Key) -> String {
        table[language]?[key] ?? table["en"]?[key] ?? ""
    }
}
