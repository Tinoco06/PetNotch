import os

extension Logger {
    init(category: String) {
        self.init(subsystem: "com.yojoalabs.projectisland", category: category)
    }
}
