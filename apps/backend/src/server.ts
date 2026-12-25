import express from 'express';

const app = express();
const port = process.env.PORT || 3000;
const instanceName = process.env.INSTANCE_NAME || 'unknown-instance';

app.get('/api/health', (req, res) => {
  res.json({
    status: 'ok',
    instance: instanceName,
    timestamp: new Date().toISOString(),
  });
});

app.listen(port, () => {
  console.log(`Backend server [${instanceName}] listening on port ${port}`);
});
