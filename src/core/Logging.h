#pragma once

// Macros de log de desenvolvimento do Atabaque Studio.
//
// São ativadas em tempo de execução pela variável de ambiente ATABAQUE_LOG
// (qualquer valor != 0). O script utilitário liga isso com a opção --logs:
//     ./scripts/atabaque.sh --logs run
//
// Uso:
//     ATB_LOG_INFO()  << "abrindo pcap" << path;
//     ATB_LOG_WARN()  << "fragmento S-TSID ausente";
//     ATB_LOG_ERROR() << "falha ao abrir" << path;
//     ATB_LOG_DEBUG() << "pacote" << n;          // só com ATABAQUE_LOG>=2
//
// Quando desligado, o custo é um teste de inteiro por chamada; nada é impresso.

#include <QDebug>
#include <QLoggingCategory>

namespace atabaque {

// Nível atual lido de ATABAQUE_LOG (cacheado). 0 = desligado, 1 = info, 2 = debug.
inline int logLevel() {
    static const int level = qEnvironmentVariableIntValue("ATABAQUE_LOG");
    return level;
}

} // namespace atabaque

#define ATB_LOG_ENABLED(lvl) (atabaque::logLevel() >= (lvl))

// Cada macro vira um no-op silencioso (QNoDebug) quando o nível não está ativo,
// preservando a sintaxe de streaming (<<) nos dois casos.
#define ATB_LOG_INFO()  if (!ATB_LOG_ENABLED(1)) {} else qInfo().noquote()    << "[atabaque]"
#define ATB_LOG_WARN()  if (!ATB_LOG_ENABLED(1)) {} else qWarning().noquote() << "[atabaque][warn]"
#define ATB_LOG_ERROR() if (!ATB_LOG_ENABLED(1)) {} else qCritical().noquote()<< "[atabaque][erro]"
#define ATB_LOG_DEBUG() if (!ATB_LOG_ENABLED(2)) {} else qDebug().noquote()   << "[atabaque][debug]"
