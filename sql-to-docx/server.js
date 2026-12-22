// server.js
const express = require('express');
const mysql = require('mysql2/promise');
const { Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell, HeadingLevel, AlignmentType, WidthType, BorderStyle } = require('docx');
const cors = require('cors');
const app = express();

app.use(cors());
app.use(express.json({ limit: '10mb' }));

// 接收前端参数：jdbcUrl, username, password, sql
app.post('/generate', async (req, res) => {
    const { jdbcUrl, username, password, sql } = req.body;

    // 从 jdbcUrl 解析 host, port, database
    // 格式：jdbc:mysql://host:port/database?params
    const urlMatch = jdbcUrl.match(/jdbc:mysql:\/\/([^:]+):(\d+)\/([^?]+)/);
    if (!urlMatch) {
        return res.status(400).json({ error: '无效的 JDBC URL 格式' });
    }
    const [, host, port, database] = urlMatch;

    let connection;
    try {
        // 1. 连接数据库
        connection = await mysql.createConnection({
            host,
            port: parseInt(port),
            user: username,
            password: password,
            database,
            charset: 'utf8mb4',
        });

        // 2. 执行查询
        const [rows] = await connection.execute(sql);
        if (!rows || rows.length === 0) {
            return res.status(400).json({ error: '查询结果为空' });
        }

        // 3. 生成 DOCX
        const headers = Object.keys(rows[0]);
        const doc = new Document({
            sections: [{
                properties: {
                    page: { margin: { top: 720, bottom: 720, left: 720, right: 720 } }
                },
                children: [
                    new Paragraph({
                        children: [new TextRun({ text: '设备信息报表', size: 32, bold: true, color: '1e293b' })],
                        alignment: AlignmentType.CENTER,
                        spacing: { after: 200 }
                    }),
                    new Paragraph({
                        children: [new TextRun({ text: `生成日期：${new Date().toLocaleString()}`, size: 18, color: '64748b' })],
                        alignment: AlignmentType.RIGHT,
                        spacing: { after: 300 }
                    }),
                    new Table({
                        width: { size: 100, type: WidthType.PERCENTAGE },
                        rows: [
                            new TableRow({
                                children: headers.map(h => new TableCell({
                                    children: [new Paragraph({
                                        children: [new TextRun({ text: h, bold: true, size: 22, color: '0f172a' })],
                                        alignment: AlignmentType.CENTER,
                                    })],
                                    shading: { fill: 'e9edf2' },
                                    borders: { top: { style: BorderStyle.SINGLE, size: 1 }, bottom: { style: BorderStyle.SINGLE, size: 1 }, left: { style: BorderStyle.SINGLE, size: 1 }, right: { style: BorderStyle.SINGLE, size: 1 } }
                                }))
                            }),
                            ...rows.map(row => new TableRow({
                                children: headers.map(h => {
                                    const val = row[h] !== undefined && row[h] !== null ? String(row[h]) : '';
                                    return new TableCell({
                                        children: [new Paragraph({
                                            children: [new TextRun({ text: val, size: 20, color: '1e293b' })],
                                            alignment: AlignmentType.LEFT,
                                        })],
                                        borders: { top: { style: BorderStyle.SINGLE, size: 1 }, bottom: { style: BorderStyle.SINGLE, size: 1 }, left: { style: BorderStyle.SINGLE, size: 1 }, right: { style: BorderStyle.SINGLE, size: 1 } }
                                    });
                                })
                            }))
                        ]
                    })
                ]
            }]
        });

        const buffer = await Packer.toBuffer(doc);
        
        // 修复：使用 RFC 5987 编码文件名
        const fileName = `设备信息_${new Date().toISOString().slice(0,10)}.docx`;
        const encodedFileName = encodeURIComponent(fileName);
        res.setHeader('Content-Disposition', `attachment; filename*=UTF-8''${encodedFileName}`);
        res.setHeader('Content-Type', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
        res.send(buffer);

    } catch (err) {
        console.error(err);
        res.status(500).json({ error: err.message });
    } finally {
        if (connection) await connection.end();
    }
});


// 新增路由：单字段 → 列表 DOCX
app.post('/generate-list', async (req, res) => {
    const { jdbcUrl, username, password, sql } = req.body;

    // 解析 JDBC URL
    const urlMatch = jdbcUrl.match(/jdbc:mysql:\/\/([^:]+):(\d+)\/([^?]+)/);
    if (!urlMatch) {
        return res.status(400).json({ error: '无效的 JDBC URL 格式' });
    }
    const [, host, port, database] = urlMatch;

    let connection;
    try {
        connection = await mysql.createConnection({
            host,
            port: parseInt(port),
            user: username,
            password: password,
            database,
            charset: 'utf8mb4',
        });

        const [rows] = await connection.execute(sql);
        if (!rows || rows.length === 0) {
            return res.status(400).json({ error: '查询结果为空，无法生成文档' });
        }

        // 提取第一列的值（如果查询多列，只取第一个字段）
        const values = rows.map(row => {
            const keys = Object.keys(row);
            return keys.length > 0 ? String(row[keys[0]]) : '';
        }).filter(v => v !== '');

        if (values.length === 0) {
            return res.status(400).json({ error: '第一列数据为空' });
        }

        // ----- 生成 DOCX（列表形式）-----
        const { Document, Packer, Paragraph, TextRun, HeadingLevel, AlignmentType } = require('docx');

        const doc = new Document({
            sections: [{
                properties: {
                    page: { margin: { top: 720, bottom: 720, left: 720, right: 720 } }
                },
                children: [
                    // 标题
                    new Paragraph({
                        children: [new TextRun({ text: '单字段数据列表', size: 32, bold: true, color: '1e293b' })],
                        alignment: AlignmentType.CENTER,
                        spacing: { after: 200 }
                    }),
                    // 日期
                    new Paragraph({
                        children: [new TextRun({ text: `生成日期：${new Date().toLocaleString()}`, size: 18, color: '64748b' })],
                        alignment: AlignmentType.RIGHT,
                        spacing: { after: 300 }
                    }),
                    // 每个值一行（带序号）
                    ...values.map((val, idx) => 
                        new Paragraph({
                            children: [
                                new TextRun({ text: `${idx+1}. `, size: 22, color: '1e293b' }),
                                new TextRun({ text: val, size: 22, color: '1e293b' })
                            ],
                            spacing: { after: 80 }
                        })
                    )
                ]
            }]
        });

        const buffer = await Packer.toBuffer(doc);

        // 文件名（中文编码）
        const fileName = `列表数据_${new Date().toISOString().slice(0,10)}.docx`;
        const encodedFileName = encodeURIComponent(fileName);
        res.setHeader('Content-Disposition', `attachment; filename*=UTF-8''${encodedFileName}`);
        res.setHeader('Content-Type', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
        res.send(buffer);

    } catch (err) {
        console.error(err);
        res.status(500).json({ error: err.message });
    } finally {
        if (connection) await connection.end();
    }
});

const PORT = 3000;
app.listen(PORT, () => {
    console.log(`后端服务运行在 http://localhost:${PORT}`);
});