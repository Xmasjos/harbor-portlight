#ifndef MARKDOWNPARSER_H
#define MARKDOWNPARSER_H

#include <QObject>
#include <QVariant>

class MarkdownParser : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(QVariantMap root READ root NOTIFY resultChanged)
    Q_PROPERTY(QVariantList blocks READ blocks NOTIFY resultChanged)
    Q_PROPERTY(QString errorString READ errorString NOTIFY resultChanged)

public:
    explicit MarkdownParser(QObject *parent = nullptr);

    QString source() const;
    void setSource(const QString &source);
    QVariantMap root() const;
    QVariantList blocks() const;
    QString errorString() const;

signals:
    void sourceChanged();
    void resultChanged();

private:
    QString m_source;
    QVariantMap m_root;
    QVariantList m_blocks;
    QString m_errorString;
};

#endif // MARKDOWNPARSER_H
