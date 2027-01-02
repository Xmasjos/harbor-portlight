#include "gifsource.h"

#include <QDir>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <qqml.h>
#include <QQmlEngine>

namespace {
constexpr qint64 maxDownloadBytes = 16 * 1024 * 1024;
constexpr qint64 bufferBytes = 64 * 1024;
constexpr int maxRedirects = 5;

bool isRemote(const QUrl &url)
{
    return url.isValid() && !url.host().isEmpty()
            && (url.scheme() == QLatin1String("http") || url.scheme() == QLatin1String("https"));
}
}

GifSource::GifSource(QObject *parent) : QObject(parent)
{
    m_timeout.setSingleShot(true);
    m_timeout.setInterval(60000);
    connect(&m_timeout, &QTimer::timeout, this, &GifSource::fail);
}

GifSource::~GifSource()
{
    cancelReply();
}

void GifSource::setSource(const QUrl &source)
{
    if (source == m_source)
        return;
    cancelReply();
    m_timeout.stop();
    m_file.reset();
    m_source = source;
    m_fileUrl.clear();
    m_redirects = 0;
    if (source.isEmpty()) {
        m_status = Null;
    } else if (source.isLocalFile()) {
        m_status = Ready;
        m_fileUrl = source;
    } else if (isRemote(source) && qmlEngine(this)) {
        // A seekable file lets QMovie rewind without keeping decoded frames in memory.
        m_file.reset(new QTemporaryFile(QDir::temp().filePath(QStringLiteral("portlight-gif-XXXXXX.gif"))));
        if (m_file->open()) {
            m_status = Loading;
            m_timeout.start();
            request(source);
        } else {
            m_file.reset();
            m_status = Error;
        }
    } else {
        m_status = Error;
    }
    emit sourceChanged();
    emit changed();
}

void GifSource::request(const QUrl &url)
{
    m_reply = qmlEngine(this)->networkAccessManager()->get(QNetworkRequest(url));
    m_reply->setReadBufferSize(bufferBytes);
    connect(m_reply.data(), &QNetworkReply::readyRead, this, &GifSource::read);
    connect(m_reply.data(), &QNetworkReply::finished, this, &GifSource::finish);
}

void GifSource::read()
{
    while (m_reply && m_reply->bytesAvailable() > 0) {
        const QByteArray chunk = m_reply->read(bufferBytes);
        if (chunk.isEmpty())
            break;
        if (m_file->pos() + chunk.size() > maxDownloadBytes || m_file->write(chunk) != chunk.size()) {
            fail();
            return;
        }
    }
}

void GifSource::finish()
{
    if (m_reply->error() != QNetworkReply::NoError) {
        fail();
        return;
    }
    const QUrl redirect = m_reply->attribute(QNetworkRequest::RedirectionTargetAttribute).toUrl();
    if (!redirect.isEmpty()) {
        const QUrl next = m_reply->url().resolved(redirect);
        cancelReply();
        if (++m_redirects > maxRedirects || !isRemote(next) || !m_file->resize(0) || !m_file->seek(0)) {
            fail();
            return;
        }
        request(next);
        return;
    }

    read();
    if (!m_reply)
        return;
    cancelReply();
    m_timeout.stop();
    if (!m_file->flush()) {
        fail();
        return;
    }
    m_file->close();
    m_fileUrl = QUrl::fromLocalFile(m_file->fileName());
    m_status = Ready;
    emit changed();
}

void GifSource::cancelReply()
{
    if (!m_reply)
        return;
    m_reply->disconnect(this);
    if (m_reply->isRunning())
        m_reply->abort();
    m_reply->deleteLater();
    m_reply.clear();
}

void GifSource::fail()
{
    cancelReply();
    m_timeout.stop();
    m_file.reset();
    m_status = Error;
    emit changed();
}
