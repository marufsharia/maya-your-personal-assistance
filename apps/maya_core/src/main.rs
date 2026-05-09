use maya_core::clipboard::listener::ClipboardMonitor;

fn main() {
    println!("MAYA Core Engine v0.1.0");
    println!("========================");
    println!("Starting clipboard monitor...");

    let monitor = ClipboardMonitor::new();
    monitor.start();

    println!("Clipboard monitor started successfully");
    println!("Press Ctrl+C to exit");

    std::thread::park();
}
