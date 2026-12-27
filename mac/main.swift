// Involucro Mac: un piccolo server su 127.0.0.1 serve la cartella web a una WKWebView.
// Serve un indirizzo http vero perché l'audio e il WebAssembly del browser funzionino.
import Cocoa
import WebKit
import Network

let radice = Bundle.main.resourceURL!.appendingPathComponent("web").standardizedFileURL
let tipi = ["html": "text/html; charset=utf-8", "js": "text/javascript", "mjs": "text/javascript", "css": "text/css",
            "json": "application/json", "wasm": "application/wasm", "ogg": "audio/ogg", "png": "image/png",
            "woff2": "font/woff2", "otf": "font/otf"]

func rispondi(_ c: NWConnection, _ ricevuto: Data) {
    c.receive(minimumIncompleteLength: 1, maximumLength: 65536) { dati, _, finito, errore in
        var tutto = ricevuto
        if let dati { tutto.append(dati) }
        if tutto.range(of: Data("\r\n\r\n".utf8)) == nil {
            if finito || errore != nil || tutto.count > 65536 { c.cancel() } else { rispondi(c, tutto) }
            return
        }
        let riga = String(decoding: tutto, as: UTF8.self).components(separatedBy: "\r\n")[0].components(separatedBy: " ")
        var percorso = riga.count > 1 ? riga[1].components(separatedBy: "?")[0] : "/"
        percorso = percorso.removingPercentEncoding ?? percorso
        if percorso == "/" { percorso = "/index.html" }
        let file = radice.appendingPathComponent(percorso).standardizedFileURL
        var stato = "404 Not Found", corpo = Data()
        // Solo file dentro la cartella web.
        if file.path.hasPrefix(radice.path + "/"), let d = try? Data(contentsOf: file) { stato = "200 OK"; corpo = d }
        let testa = "HTTP/1.1 \(stato)\r\nContent-Type: \(tipi[file.pathExtension] ?? "application/octet-stream")\r\nContent-Length: \(corpo.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
        c.send(content: Data(testa.utf8) + corpo, completion: .contentProcessed { _ in c.cancel() })
    }
}

final class App: NSObject, NSApplicationDelegate {
    var finestra: NSWindow!, vista: WKWebView!, server: NWListener?

    func applicationDidFinishLaunching(_ n: Notification) {
        let conf = WKWebViewConfiguration()
        conf.mediaTypesRequiringUserActionForPlayback = []
        vista = WKWebView(frame: .zero, configuration: conf)
        finestra = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1150, height: 800),
                            styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        finestra.title = "Traspositore cbach"
        finestra.contentView = vista
        finestra.center()
        finestra.setFrameAutosaveName("principale")
        finestra.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        ascolta(47831)
    }

    // La porta è fissa, così la pagina ritrova ciò che ricorda; se è occupata si prova la successiva.
    func ascolta(_ porta: UInt16) {
        let p = NWParameters.tcp
        p.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: porta)!)
        guard let l = try? NWListener(using: p) else { return fallito(porta) }
        l.newConnectionHandler = { c in c.start(queue: .global()); rispondi(c, Data()) }
        l.stateUpdateHandler = { [weak self] s in
            DispatchQueue.main.async {
                if case .ready = s { self?.vista.load(URLRequest(url: URL(string: "http://127.0.0.1:\(porta)/")!)) }
                if case .failed = s { l.cancel(); self?.fallito(porta) }
            }
        }
        server = l
        l.start(queue: .global())
    }
    func fallito(_ porta: UInt16) {
        if porta < 47841 { ascolta(porta + 1) }
        else { vista.loadHTMLString("<p>Impossibile avviare il server locale.</p>", baseURL: nil) }
    }
    @objc func ricarica() { vista.reload() }
    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
let delegato = App()
app.delegate = delegato
app.setActivationPolicy(.regular)

let barra = NSMenu()
func menu(_ titolo: String, _ voci: [(String, Selector, String)]) {
    let voce = NSMenuItem(); barra.addItem(voce)
    let m = NSMenu(title: titolo); voce.submenu = m
    for (t, a, k) in voci { m.addItem(withTitle: t, action: a, keyEquivalent: k) }
}
menu("Traspositore cbach", [("Esci", #selector(NSApplication.terminate(_:)), "q")])
menu("Modifica", [("Taglia", #selector(NSText.cut(_:)), "x"), ("Copia", #selector(NSText.copy(_:)), "c"),
                  ("Incolla", #selector(NSText.paste(_:)), "v"), ("Seleziona tutto", #selector(NSText.selectAll(_:)), "a")])
menu("Vista", [("Ricarica", #selector(App.ricarica), "r")])
menu("Finestra", [("Riduci", #selector(NSWindow.performMiniaturize(_:)), "m"), ("Chiudi", #selector(NSWindow.performClose(_:)), "w")])
app.mainMenu = barra
app.run()
