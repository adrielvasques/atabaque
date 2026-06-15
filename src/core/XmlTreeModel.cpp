#include "core/XmlTreeModel.h"

#include <QDomDocument>
#include <QDomElement>
#include <QDomNamedNodeMap>
#include <QFile>

XmlTreeModel::XmlTreeModel(QObject* parent)
    : QAbstractItemModel(parent) {
    root_ = new Node();
}

XmlTreeModel::~XmlTreeModel() {
    delete root_;
}

// ----------------- IO / conteudo -----------------

void XmlTreeModel::clear() {
    beginResetModel();
    delete root_;
    root_ = new Node();
    idMap_.clear();
    nextId_ = 1;
    endResetModel();
    undoStack_.clear();
    redoStack_.clear();
    setModified(false);
    emit historyChanged();
}

void XmlTreeModel::applyXml(const QString& xml) {
    beginResetModel();
    delete root_;
    root_ = new Node();
    idMap_.clear();
    nextId_ = 1;

    const QString trimmed = xml.trimmed();
    if (!trimmed.isEmpty()) {
        QDomDocument doc;
        QString errorMsg;
        int errorLine = 0;
        int errorColumn = 0;
        if (doc.setContent(trimmed, &errorMsg, &errorLine, &errorColumn)) {
            const QDomElement docElement = doc.documentElement();
            if (!docElement.isNull())
                root_->children.append(buildFrom(docElement, root_));
        } else {
            Node* err = new Node();
            err->type = TextNode;
            err->parent = root_;
            err->value = QStringLiteral("Erro de parse XML (linha %1, col %2): %3")
                             .arg(errorLine).arg(errorColumn).arg(errorMsg);
            registerNode(err);
            root_->children.append(err);
        }
    }
    endResetModel();
}

void XmlTreeModel::setXml(const QString& xml) {
    applyXml(xml);
    undoStack_.clear();
    redoStack_.clear();
    setModified(false);
    emit historyChanged();
}

void XmlTreeModel::newDocument(const QString& rootTag) {
    beginResetModel();
    delete root_;
    root_ = new Node();
    idMap_.clear();
    nextId_ = 1;
    Node* el = new Node();
    el->type = ElementNode;
    el->name = rootTag.isEmpty() ? QStringLiteral("root") : rootTag;
    el->parent = root_;
    registerNode(el);
    root_->children.append(el);
    endResetModel();
    undoStack_.clear();
    redoStack_.clear();
    setCurrentPath(QString());
    setModified(true);
    emit historyChanged();
}

bool XmlTreeModel::loadFromFile(const QString& path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return false;
    const QString content = QString::fromUtf8(file.readAll());
    file.close();
    applyXml(content);
    undoStack_.clear();
    redoStack_.clear();
    setCurrentPath(path);
    setModified(false);
    emit historyChanged();
    return true;
}

bool XmlTreeModel::saveToFile(const QString& path) {
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return false;
    file.write(toXmlString().toUtf8());
    file.close();
    setCurrentPath(path);
    setModified(false);
    return true;
}

XmlTreeModel::Node* XmlTreeModel::buildFrom(const QDomNode& dom, Node* parentNode) {
    Node* node = new Node();
    node->parent = parentNode;

    if (dom.isElement()) {
        const QDomElement el = dom.toElement();
        node->type = ElementNode;
        node->name = el.tagName();
        const QDomNamedNodeMap attrs = el.attributes();
        for (int i = 0; i < attrs.count(); ++i) {
            const QDomNode a = attrs.item(i);
            node->attrs.append({ a.nodeName(), a.nodeValue() });
        }
    } else if (dom.isComment()) {
        node->type = CommentNode;
        node->value = dom.nodeValue().trimmed();
    } else if (dom.isCDATASection()) {
        node->type = CDataNode;
        node->value = dom.nodeValue();
    } else if (dom.isText()) {
        node->type = TextNode;
        node->value = dom.nodeValue().trimmed();
    }

    registerNode(node);

    // Coleta filhos significativos (ignora whitespace puro).
    QList<QDomNode> kids;
    for (QDomNode child = dom.firstChild(); !child.isNull(); child = child.nextSibling()) {
        if (child.isText() && child.nodeValue().trimmed().isEmpty())
            continue;
        kids.append(child);
    }

    // Folha: elemento com exatamente 1 filho de texto -> dobra o texto no proprio
    // elemento (value), sem criar no filho. Vira <tag>valor</tag> em uma linha.
    if (node->type == ElementNode && kids.size() == 1 && kids.first().isText()) {
        node->value = kids.first().nodeValue().trimmed();
        return node;
    }

    for (const QDomNode& child : kids)
        node->children.append(buildFrom(child, node));
    return node;
}

void XmlTreeModel::registerNode(Node* node) {
    if (node->id == 0)
        node->id = nextId_++;
    idMap_.insert(node->id, node);
}

void XmlTreeModel::unregisterRecursive(Node* node) {
    idMap_.remove(node->id);
    for (Node* c : node->children)
        unregisterRecursive(c);
}

XmlTreeModel::Node* XmlTreeModel::nodeById(int id) const {
    return idMap_.value(id, nullptr);
}

// ----------------- Tree plumbing -----------------

XmlTreeModel::Node* XmlTreeModel::nodeFromIndex(const QModelIndex& index) const {
    if (!index.isValid())
        return root_;
    return static_cast<Node*>(index.internalPointer());
}

QModelIndex XmlTreeModel::indexForNode(Node* node) const {
    if (!node || node == root_ || !node->parent)
        return {};
    const int row = node->parent->children.indexOf(node);
    if (row < 0)
        return {};
    return createIndex(row, 0, node);
}

QModelIndex XmlTreeModel::index(int row, int column, const QModelIndex& parent) const {
    if (!hasIndex(row, column, parent))
        return {};
    Node* parentNode = nodeFromIndex(parent);
    if (!parentNode || row < 0 || row >= parentNode->children.size())
        return {};
    return createIndex(row, column, parentNode->children.at(row));
}

QModelIndex XmlTreeModel::parent(const QModelIndex& child) const {
    if (!child.isValid())
        return {};
    Node* node = nodeFromIndex(child);
    if (!node || !node->parent || node->parent == root_)
        return {};
    return indexForNode(node->parent);
}

int XmlTreeModel::rowCount(const QModelIndex& parent) const {
    if (parent.column() > 0)
        return 0;
    Node* parentNode = nodeFromIndex(parent);
    return parentNode ? parentNode->children.size() : 0;
}

int XmlTreeModel::columnCount(const QModelIndex&) const {
    return 1;
}

QVariant XmlTreeModel::data(const QModelIndex& index, int role) const {
    if (!index.isValid())
        return {};
    Node* node = nodeFromIndex(index);
    if (!node)
        return {};
    switch (role) {
    case NodeTypeRole:      return node->type;
    case TagNameRole:       return node->name;
    case AttributesTextRole: return attributesText(node);
    case ValueRole:         return node->value;
    case NodeIdRole:        return node->id;
    case Qt::DisplayRole:   return node->type == ElementNode ? node->name : node->value;
    default:                return {};
    }
}

QHash<int, QByteArray> XmlTreeModel::roleNames() const {
    return {
        { NodeTypeRole, "nodeType" },
        { TagNameRole, "tagName" },
        { AttributesTextRole, "attributesText" },
        { ValueRole, "value" },
        { NodeIdRole, "nodeId" }
    };
}

// ----------------- Edicao -----------------

void XmlTreeModel::setTagName(int id, const QString& name) {
    Node* node = nodeById(id);
    if (!node || node->type != ElementNode || node->name == name)
        return;
    pushUndo();
    node->name = name;
    const QModelIndex idx = indexForNode(node);
    emit dataChanged(idx, idx, { TagNameRole, Qt::DisplayRole });
    setModified(true);
}

void XmlTreeModel::setValue(int id, const QString& value) {
    Node* node = nodeById(id);
    if (!node)
        return;
    // Elemento container (tem filhos-elemento): texto nao se aplica.
    if (node->type == ElementNode && !node->children.isEmpty())
        return;
    if (node->value == value)
        return;
    pushUndo();
    node->value = value;
    const QModelIndex idx = indexForNode(node);
    emit dataChanged(idx, idx, { ValueRole, Qt::DisplayRole });
    setModified(true);
}

QVariantList XmlTreeModel::attributes(int id) const {
    QVariantList out;
    Node* node = nodeById(id);
    if (!node)
        return out;
    for (const auto& a : node->attrs) {
        QVariantMap m;
        m.insert(QStringLiteral("name"), a.first);
        m.insert(QStringLiteral("value"), a.second);
        out.append(m);
    }
    return out;
}

void XmlTreeModel::setAttribute(int id, const QString& name, const QString& value) {
    Node* node = nodeById(id);
    if (!node || node->type != ElementNode || name.isEmpty())
        return;
    pushUndo();
    bool found = false;
    for (auto& a : node->attrs) {
        if (a.first == name) { a.second = value; found = true; break; }
    }
    if (!found)
        node->attrs.append({ name, value });
    const QModelIndex idx = indexForNode(node);
    emit dataChanged(idx, idx, { AttributesTextRole });
    setModified(true);
}

void XmlTreeModel::renameAttribute(int id, const QString& oldName, const QString& newName) {
    Node* node = nodeById(id);
    if (!node || oldName == newName || newName.isEmpty())
        return;
    pushUndo();
    for (auto& a : node->attrs) {
        if (a.first == oldName) { a.first = newName; break; }
    }
    const QModelIndex idx = indexForNode(node);
    emit dataChanged(idx, idx, { AttributesTextRole });
    setModified(true);
}

void XmlTreeModel::removeAttribute(int id, const QString& name) {
    Node* node = nodeById(id);
    if (!node)
        return;
    pushUndo();
    for (int i = 0; i < node->attrs.size(); ++i) {
        if (node->attrs[i].first == name) { node->attrs.removeAt(i); break; }
    }
    const QModelIndex idx = indexForNode(node);
    emit dataChanged(idx, idx, { AttributesTextRole });
    setModified(true);
}

int XmlTreeModel::addChildElement(int id, const QString& tag) {
    Node* parentNode = nodeById(id);
    if (!parentNode || parentNode->type != ElementNode)
        return -1;
    pushUndo();
    const int row = parentNode->children.size();
    beginInsertRows(indexForNode(parentNode), row, row);
    Node* child = new Node();
    child->type = ElementNode;
    child->name = tag.isEmpty() ? QStringLiteral("element") : tag;
    child->parent = parentNode;
    registerNode(child);
    parentNode->children.append(child);
    endInsertRows();
    setModified(true);
    return child->id;
}

int XmlTreeModel::addSiblingAfter(int id, const QString& tag) {
    Node* node = nodeById(id);
    if (!node || !node->parent || node->parent == root_)
        return -1; // nao cria segundo elemento raiz
    Node* parentNode = node->parent;
    const int row = parentNode->children.indexOf(node) + 1;
    pushUndo();
    beginInsertRows(indexForNode(parentNode), row, row);
    Node* sib = new Node();
    sib->type = ElementNode;
    sib->name = tag.isEmpty() ? QStringLiteral("element") : tag;
    sib->parent = parentNode;
    registerNode(sib);
    parentNode->children.insert(row, sib);
    endInsertRows();
    setModified(true);
    return sib->id;
}

void XmlTreeModel::removeNode(int id) {
    Node* node = nodeById(id);
    if (!node || !node->parent)
        return;
    Node* parentNode = node->parent;
    const int row = parentNode->children.indexOf(node);
    if (row < 0)
        return;
    pushUndo();
    beginRemoveRows(indexForNode(parentNode), row, row);
    parentNode->children.removeAt(row);
    unregisterRecursive(node);
    delete node;
    endRemoveRows();
    setModified(true);
}

void XmlTreeModel::moveNode(int id, int delta) {
    Node* node = nodeById(id);
    if (!node || !node->parent || delta == 0)
        return;
    Node* parentNode = node->parent;
    const int row = parentNode->children.indexOf(node);
    const int target = row + delta;
    if (target < 0 || target >= parentNode->children.size())
        return;
    pushUndo();
    const QModelIndex parentIdx = indexForNode(parentNode);
    const int destination = delta > 0 ? target + 1 : target;
    if (beginMoveRows(parentIdx, row, row, parentIdx, destination)) {
        parentNode->children.move(row, target);
        endMoveRows();
        setModified(true);
    }
}

QVariantList XmlTreeModel::childRows(int id) const {
    QVariantList out;
    Node* node = nodeById(id);
    if (!node)
        return out;
    for (Node* c : node->children) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), c->id);
        m.insert(QStringLiteral("type"), c->type);
        m.insert(QStringLiteral("name"), c->type == ElementNode ? c->name : QString());
        m.insert(QStringLiteral("value"), c->value);
        m.insert(QStringLiteral("hasChildren"), !c->children.isEmpty());
        out.append(m);
    }
    return out;
}

QVariantMap XmlTreeModel::nodeInfo(int id) const {
    QVariantMap m;
    Node* node = nodeById(id);
    if (!node)
        return m;
    m.insert(QStringLiteral("id"), node->id);
    m.insert(QStringLiteral("type"), node->type);
    m.insert(QStringLiteral("name"), node->name);
    m.insert(QStringLiteral("value"), node->value);
    m.insert(QStringLiteral("attrCount"), node->attrs.size());
    m.insert(QStringLiteral("hasChildren"), !node->children.isEmpty());
    return m;
}

// ----------------- Historico -----------------

void XmlTreeModel::pushUndo() {
    if (restoring_)
        return;
    undoStack_.append(toXmlString());
    redoStack_.clear();
    emit historyChanged();
}

void XmlTreeModel::undo() {
    if (undoStack_.isEmpty())
        return;
    redoStack_.append(toXmlString());
    const QString snapshot = undoStack_.takeLast();
    restoring_ = true;
    applyXml(snapshot);
    restoring_ = false;
    setModified(true);
    emit historyChanged();
}

void XmlTreeModel::redo() {
    if (redoStack_.isEmpty())
        return;
    undoStack_.append(toXmlString());
    const QString snapshot = redoStack_.takeLast();
    restoring_ = true;
    applyXml(snapshot);
    restoring_ = false;
    setModified(true);
    emit historyChanged();
}

// ----------------- Serializacao -----------------

QString XmlTreeModel::escapeText(const QString& s) {
    QString r = s;
    r.replace(QLatin1Char('&'), QStringLiteral("&amp;"));
    r.replace(QLatin1Char('<'), QStringLiteral("&lt;"));
    r.replace(QLatin1Char('>'), QStringLiteral("&gt;"));
    return r;
}

QString XmlTreeModel::escapeAttr(const QString& s) {
    QString r = escapeText(s);
    r.replace(QLatin1Char('"'), QStringLiteral("&quot;"));
    return r;
}

QString XmlTreeModel::attributesText(const Node* node) {
    QStringList parts;
    parts.reserve(node->attrs.size());
    for (const auto& a : node->attrs)
        parts << QStringLiteral("%1=\"%2\"").arg(a.first, a.second);
    return parts.join(QLatin1Char(' '));
}

void XmlTreeModel::serializeNode(const Node* node, QString& out, int depth) const {
    const QString indent(depth * 4, QLatin1Char(' '));

    if (node->type == ElementNode) {
        out += indent + QLatin1Char('<') + node->name;
        for (const auto& a : node->attrs)
            out += QStringLiteral(" %1=\"%2\"").arg(a.first, escapeAttr(a.second));

        if (node->children.isEmpty()) {
            if (node->value.isEmpty()) {
                out += QStringLiteral("/>\n");
            } else {
                out += QStringLiteral(">%1</%2>\n")
                           .arg(escapeText(node->value), node->name);
            }
            return;
        }
        if (node->children.size() == 1 && node->children.first()->type == TextNode) {
            out += QStringLiteral(">%1</%2>\n")
                       .arg(escapeText(node->children.first()->value), node->name);
            return;
        }
        out += QStringLiteral(">\n");
        for (const Node* c : node->children)
            serializeNode(c, out, depth + 1);
        out += indent + QStringLiteral("</%1>\n").arg(node->name);
    } else if (node->type == TextNode) {
        out += indent + escapeText(node->value) + QLatin1Char('\n');
    } else if (node->type == CommentNode) {
        out += indent + QStringLiteral("<!-- %1 -->\n").arg(node->value);
    } else if (node->type == CDataNode) {
        out += indent + QStringLiteral("<![CDATA[%1]]>\n").arg(node->value);
    }
}

QString XmlTreeModel::toXmlString() const {
    QString out = QStringLiteral("<?xml version=\"1.0\" encoding=\"utf-8\"?>\n");
    for (const Node* c : root_->children)
        serializeNode(c, out, 0);
    return out;
}

// ----------------- Estado -----------------

void XmlTreeModel::setModified(bool value) {
    if (modified_ == value)
        return;
    modified_ = value;
    emit modifiedChanged();
}

void XmlTreeModel::setCurrentPath(const QString& path) {
    if (currentPath_ == path)
        return;
    currentPath_ = path;
    emit currentPathChanged();
}
