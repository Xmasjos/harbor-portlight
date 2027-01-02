#ifndef GIFSOURCE_H
#define GIFSOURCE_H

#include <QObject>
#include <QPointer>
#include <QTemporaryFile>
#include <QTimer>
#include <QUrl>
#include <memory>

class QNetworkReply;

class GifSource : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QUrl source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(QUrl fileUrl READ fileUrl NOTIFY changed)
    Q_PROPERTY(Status status READ status NOTIFY changed)

public:
    enum Status { Null, Loading, Ready, Error };
    Q_ENUM(Status)

    explicit GifSource(QObject *parent = nullptr);
    ~GifSource() override;

    QUrl source() const { return m_source; }
    QUrl fileUrl() const { return m_fileUrl; }
    Status status() const { return m_status; }
    void setSource(const QUrl &source);

signals:
    void sourceChanged();
    void changed();

private:
    void request(const QUrl &url);
    void read();
    void finish();
    void cancelReply();
    void fail();

    QUrl m_source;
    QUrl m_fileUrl;
    Status m_status = Null;
    QPointer<QNetworkReply> m_reply;
    std::unique_ptr<QTemporaryFile> m_file;
    QTimer m_timeout;
    int m_redirects = 0;
};

#endif
