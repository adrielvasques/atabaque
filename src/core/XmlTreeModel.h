#pragma once

#include <QAbstractItemModel>
#include <QHash>
#include <QList>
#include <QPair>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

class QDomNode;

// Modelo de arvore editavel para inspecionar e editar XML de sinalizacao.
// Edicao via nodeId (inteiro estavel) para evitar friccao de QModelIndex no QML.
class XmlTreeModel : public QAbstractItemModel {
    Q_OBJECT
    Q_PROPERTY(bool modified READ modified NOTIFY modifiedChanged)
    Q_PROPERTY(QString currentPath READ currentPath NOTIFY currentPathChanged)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY historyChanged)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY historyChanged)

public:
    enum NodeType {
        ElementNode = 0,
        TextNode,
        CommentNode,
        CDataNode
    };
    Q_ENUM(NodeType)

    enum Roles {
        NodeTypeRole = Qt::UserRole + 1,
        TagNameRole,
        AttributesTextRole,
        ValueRole,
        NodeIdRole
    };

    explicit XmlTreeModel(QObject* parent = nullptr);
    ~XmlTreeModel() override;

    // ----- QAbstractItemModel -----
    QModelIndex index(int row, int column, const QModelIndex& parent = {}) const override;
    QModelIndex parent(const QModelIndex& child) const override;
    int rowCount(const QModelIndex& parent = {}) const override;
    int columnCount(const QModelIndex& parent = {}) const override;
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    // ----- Propriedades -----
    bool modified() const { return modified_; }
    QString currentPath() const { return currentPath_; }
    bool canUndo() const { return !undoStack_.isEmpty(); }
    bool canRedo() const { return !redoStack_.isEmpty(); }

    // ----- Conteudo / IO -----
    Q_INVOKABLE void setXml(const QString& xml);
    Q_INVOKABLE void clear();
    Q_INVOKABLE bool loadFromFile(const QString& path);
    Q_INVOKABLE bool saveToFile(const QString& path);
    Q_INVOKABLE QString toXmlString() const;
    Q_INVOKABLE void newDocument(const QString& rootTag = QStringLiteral("root"));

    // ----- Edicao (por id) -----
    Q_INVOKABLE void setTagName(int id, const QString& name);
    Q_INVOKABLE void setValue(int id, const QString& value);
    Q_INVOKABLE QVariantList attributes(int id) const;
    Q_INVOKABLE void setAttribute(int id, const QString& name, const QString& value);
    Q_INVOKABLE void renameAttribute(int id, const QString& oldName, const QString& newName);
    Q_INVOKABLE void removeAttribute(int id, const QString& name);
    Q_INVOKABLE int addChildElement(int id, const QString& tag);
    Q_INVOKABLE int addSiblingAfter(int id, const QString& tag);
    Q_INVOKABLE void removeNode(int id);
    Q_INVOKABLE void moveNode(int id, int delta);
    Q_INVOKABLE QVariantList childRows(int id) const;
    Q_INVOKABLE QVariantMap nodeInfo(int id) const;

    // ----- Historico -----
    Q_INVOKABLE void undo();
    Q_INVOKABLE void redo();

signals:
    void modifiedChanged();
    void currentPathChanged();
    void historyChanged();

private:
    struct Node {
        int id = 0;
        int type = ElementNode;
        QString name;
        QString value;
        QVector<QPair<QString, QString>> attrs;
        Node* parent = nullptr;
        QList<Node*> children;
        ~Node() { qDeleteAll(children); }
    };

    Node* nodeFromIndex(const QModelIndex& index) const;
    QModelIndex indexForNode(Node* node) const;
    Node* nodeById(int id) const;
    Node* buildFrom(const QDomNode& dom, Node* parentNode);
    void registerNode(Node* node);
    void unregisterRecursive(Node* node);
    void serializeNode(const Node* node, QString& out, int depth) const;

    void applyXml(const QString& xml);
    void setModified(bool value);
    void setCurrentPath(const QString& path);
    void pushUndo();

    static QString escapeText(const QString& s);
    static QString escapeAttr(const QString& s);
    static QString attributesText(const Node* node);

    Node* root_ = nullptr;
    QHash<int, Node*> idMap_;
    int nextId_ = 1;
    bool modified_ = false;
    QString currentPath_;
    QStringList undoStack_;
    QStringList redoStack_;
    bool restoring_ = false;
};
