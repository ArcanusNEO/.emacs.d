;;; custom.el -*- lexical-binding: t; -*-

(setq-default eglot-jdtls-command
              '("jdtls" "-data" :workspace
                "--jvm-arg=-javaagent:/usr/local/lib/java/lombok.jar"))

(setq-default eglot-groovy-language-server-command
              '("groovy-language-server-edt" "-data" :workspace
                :initializationOptions (:delegatedClasspathStartup :json-false)))

(setq-default jdecomp-decompiler-paths '((cfr . "/usr/local/lib/java/cfr.jar")))

(plist-put minuet-openai-fim-compatible-options :end-point "https://api.deepseek.com/beta/completions")
(plist-put minuet-openai-fim-compatible-options :api-key (lambda () "sk-"))
(plist-put minuet-openai-fim-compatible-options :model "deepseek-flash")
