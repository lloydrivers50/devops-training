#!/bin/bash
set -e

exec > >(tee /var/log/user-data.log) 2>&1
echo "Starting userdata script at $(date)"

dnf update -y
dnf install -y nginx aws-cli

systemctl enable nginx

aws s3 cp s3://${s3_bucket_name}/index.html /usr/share/nginx/html/index.html

chown nginx:nginx /usr/share/nginx/html/index.html
chmod 644 /usr/share/nginx/html/index.html

systemctl start nginx

echo "Userdata script completed at $(date)"
