#ifndef VAULTSEARCH_H
#define VAULTSEARCH_H

#include <QVariantMap>

class QString;

class VaultSearch
{
public:
    static QVariantMap searchNotes(const QString &vaultPath, const QString &query);
};

#endif // VAULTSEARCH_H
