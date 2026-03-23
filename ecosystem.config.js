// ecosystem.config.js  —  PM2 process manager config
module.exports = {
  apps: [
    {
      name:        'sol-ema-monitor',
      script:      'src/index.js',
      instances:   1,
      autorestart: true,
      watch:       false,
      max_memory_restart: '512M',
      env: {
        NODE_ENV: 'production',
      },
      log_date_format: 'YYYY-MM-DD HH:mm:ss',
      error_file:  'logs/pm2-error.log',
      out_file:    'logs/pm2-out.log',
      merge_logs:  true,
    },
  ],
};
