#ifndef MARKDOWNPARSER_H
#define MARKDOWNPARSER_H

#include "markdownast.h"

class MarkdownParser : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(MarkdownAst *root READ root CONSTANT)
    Q_PROPERTY(QString errorString READ errorString NOTIFY errorChanged)

public:
    explicit MarkdownParser(QObject *parent = nullptr);

    QString source() const;
    void setSource(const QString &source);
    MarkdownAst *root() const;
    QString errorString() const;
    Q_INVOKABLE void reparse();

signals:
    void sourceChanged();
    void errorChanged();

private:
    void rebuild(const QString &previousSource);

    QString m_source;
    MarkdownAst *m_root;
    QString m_errorString;
    int m_nextId = 1;
};

#endif // MARKDOWNPARSER_H
