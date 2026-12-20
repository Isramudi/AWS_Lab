output "alb_url" {
  description = "Buka URL ini di browser untuk mengecek halaman Nginx"
  value       = "http://${aws_lb.public.dns_name}"
}
