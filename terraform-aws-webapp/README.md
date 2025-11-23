# Terraform AWS Web Application

A production-ready Terraform project that deploys a highly available web application on AWS with the following components:

- **EC2 Instances**: Host the web application with nginx
- **S3 Bucket**: Stores static HTML content
- **Application Load Balancer**: Distributes traffic with TLS termination
- **Route53**: DNS management
- **ACM Certificate**: SSL/TLS certificate for HTTPS

## Architecture

```
Internet
    |
    v
Route53 (DNS)
    |
    v
Application Load Balancer (HTTPS/TLS Termination)
    |
    +-- Target Group
         |
         +-- EC2 Instance 1 (AZ-1) --> S3 Bucket (Static Content)
         |
         +-- EC2 Instance 2 (AZ-2) --> S3 Bucket (Static Content)
```

## Prerequisites

1. **AWS Account** with appropriate permissions
2. **Terraform** >= 1.0 installed
3. **AWS CLI** configured with credentials
4. **Route53 Hosted Zone** for your domain
5. **EC2 Key Pair** (optional, for SSH access)

## Project Structure

```
terraform-aws-webapp/
├── main.tf                    # Root module - orchestrates all resources
├── variables.tf               # Root-level variable definitions
├── outputs.tf                 # Root-level outputs
├── terraform.tfvars.example   # Example variable values (copy to terraform.tfvars)
├── .gitignore                 # Git ignore file
├── README.md                  # This file
│
├── modules/
│   ├── s3/                    # S3 bucket module
│   │   ├── main.tf           # S3 bucket and configurations
│   │   ├── variables.tf      # S3 module variables
│   │   └── outputs.tf        # S3 module outputs
│   │
│   ├── ec2-instance/          # EC2 instance module
│   │   ├── main.tf           # EC2 instances and IAM roles
│   │   ├── variables.tf      # EC2 module variables
│   │   ├── outputs.tf        # EC2 module outputs
│   │   └── userdata.sh       # Userdata script for nginx setup
│   │
│   └── alb/                   # Application Load Balancer module
│       ├── main.tf           # ALB, target group, and listeners
│       ├── variables.tf      # ALB module variables
│       └── outputs.tf        # ALB module outputs
```

## Quick Start

### 1. Clone and Configure

```bash
# Navigate to the project directory
cd terraform-aws-webapp

# Copy the example variables file
cp terraform.tfvars.example terraform.tfvars

# Edit terraform.tfvars with your values
nano terraform.tfvars
```

### 2. Required Variables

Edit `terraform.tfvars` and set these required values:

```hcl
# Your domain (must exist in Route53)
domain_name = "example.com"

# Globally unique S3 bucket name
s3_bucket_name = "my-unique-webapp-content-12345"

# AMI ID for your region
# Find using: aws ec2 describe-images --owners amazon --filters "Name=name,Values=al2023-ami-2023*" --query 'sort_by(Images, &CreationDate)[-1].ImageId'
ami_id = "ami-xxxxxxxxxxxxxxxxx"
```

### 3. Find Your AMI

```bash
# For Amazon Linux 2023 (recommended)
aws ec2 describe-images \
  --owners amazon \
  --filters "Name=name,Values=al2023-ami-2023*" \
  --query 'sort_by(Images, &CreationDate)[-1].ImageId' \
  --output text
```

### 4. Deploy Infrastructure

```bash
# Initialize Terraform (downloads providers and modules)
terraform init

# Preview changes
terraform plan

# Apply changes
terraform apply
```

### 5. Upload Your HTML Content

```bash
# Create a simple index.html
cat > index.html <<EOF
<!DOCTYPE html>
<html>
<head>
    <title>My Web App</title>
</head>
<body>
    <h1>Hello from AWS!</h1>
    <p>This content is served from EC2 instances behind an ALB.</p>
</body>
</html>
EOF

# Upload to S3
aws s3 cp index.html s3://YOUR-BUCKET-NAME/
```

### 6. Access Your Application

After deployment completes (5-10 minutes):

```bash
# Get the outputs
terraform output

# Access via ALB DNS (immediate)
curl http://$(terraform output -raw alb_dns_name)

# Access via your domain (after DNS propagation, 5-60 minutes)
curl https://$(terraform output -raw application_url)
```

## Important Notes

### DNS Propagation
- The ACM certificate validation can take 5-10 minutes
- DNS propagation for your domain can take 5-60 minutes
- You can access the application immediately via the ALB DNS name

### Security Best Practices Implemented
- ✅ EC2 instances only accept traffic from ALB (not public internet)
- ✅ S3 bucket is private (accessed via IAM role, not public)
- ✅ HTTPS with automatic HTTP → HTTPS redirect
- ✅ IMDSv2 enforced on EC2 instances
- ✅ TLS 1.2+ only with modern cipher suites
- ✅ Security groups with principle of least privilege

### Cost Considerations
- **Free Tier Eligible**: t3.micro instances, S3, Route53 (first hosted zone)
- **Paid Services**: ALB (~$16/month), additional data transfer, Route53 queries
- Total estimated cost: ~$20-30/month for minimal usage

## Customization

### Adding More Instances

Edit `terraform.tfvars`:
```hcl
instance_count = 4  # Change from 2 to 4
```

### Using a Custom VPC

The current configuration uses the default VPC. For production, create a custom VPC module:

1. Create `modules/vpc/` with public/private subnets
2. Update `main.tf` to use the VPC module
3. Place ALB in public subnets, EC2 in private subnets
4. Add NAT Gateway for EC2 internet access

### Adding Auto Scaling

Replace the EC2 module with an Auto Scaling Group:

1. Create launch template
2. Define auto scaling group
3. Attach to ALB target group
4. Configure scaling policies

## Troubleshooting

### Certificate Validation Stuck
- Verify domain exists in Route53
- Check that the hosted zone is public, not private
- DNS validation records should appear in Route53 automatically

### EC2 Instances Unhealthy
```bash
# SSH into instance (if key_name is set)
ssh -i your-key.pem ec2-user@INSTANCE_IP

# Check userdata execution
sudo cat /var/log/user-data.log

# Check nginx status
sudo systemctl status nginx

# Verify S3 download worked
ls -la /usr/share/nginx/html/
```

### Cannot Access Application
1. Check security groups allow traffic
2. Verify target group shows healthy instances
3. Wait for DNS propagation (use ALB DNS name to test)
4. Check CloudWatch logs for errors

## Cleanup

To destroy all resources:

```bash
# Preview what will be destroyed
terraform plan -destroy

# Destroy all resources
terraform destroy
```

**Note**: If you have deletion protection enabled on the ALB, you must disable it first.

## Module Documentation

### S3 Module (`modules/s3/`)
Creates a private S3 bucket with:
- Server-side encryption (AES256)
- Optional versioning
- Public access blocked
- Lifecycle policies (commented out)

### EC2 Module (`modules/ec2-instance/`)
Creates EC2 instances with:
- IAM role for S3 access
- Userdata script for nginx installation
- Distribution across multiple AZs
- IMDSv2 enforcement

### ALB Module (`modules/alb/`)
Creates Application Load Balancer with:
- HTTPS listener with TLS termination
- HTTP → HTTPS redirect
- Target group with health checks
- Cross-zone load balancing

## Dependencies

### Resource Dependencies
```
Route53 Hosted Zone (pre-existing)
    ↓
ACM Certificate
    ↓
ACM Certificate Validation
    ↓
ALB (with certificate)
    ↓
Route53 A Record → ALB

S3 Bucket
    ↓
EC2 Instances (IAM role grants S3 access)
    ↓
Target Group Attachments
```

## Contributing

This is a scaffold project for learning. Feel free to:
- Add modules (e.g., VPC, RDS, CloudWatch)
- Implement Auto Scaling
- Add CI/CD integration
- Enhance security (WAF, Shield, GuardDuty)

## License

This project is provided as-is for educational purposes.

## Additional Resources

- [Terraform AWS Provider Documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS Well-Architected Framework](https://aws.amazon.com/architecture/well-architected/)
- [Terraform Best Practices](https://www.terraform-best-practices.com/)
