"use strict";

(function downloadButtons() {
    if (!window.playground_copyable) {
        return;
    }

    Array.from(document.querySelectorAll("pre code")).forEach(function (block) {
        const pre_block = block.parentNode;
        if (pre_block.classList.contains("playground")) {
            return;
        }

        const downloadableClass = Array.from(block.classList).find(c => c.startsWith("downloadable:"));
        if (!downloadableClass) {
            return;
        }
        const filename = downloadableClass.split(":")[1];

        let buttons = pre_block.querySelector(".buttons");
        if (!buttons) {
            buttons = document.createElement("div");
            buttons.className = "buttons";
            pre_block.insertBefore(buttons, pre_block.firstChild);
        }

        const downloadButton = document.createElement("button");
        downloadButton.className = "fa fa-download download-button";
        downloadButton.title = "Download as " + filename;
        downloadButton.setAttribute("aria-label", downloadButton.title);
        downloadButton.addEventListener("click", function () {
            const content = playground_text(pre_block, false);
            const blob = new Blob([content], { type: "text/plain" });
            const url = window.URL.createObjectURL(blob);
            const a = document.createElement("a");
            a.href = url;
            a.download = filename;
            a.click();
            window.URL.revokeObjectURL(url);
        });

        buttons.insertBefore(downloadButton, buttons.firstChild);
    });
})();
