variable "hcloud_token" {
  type      = string
  sensitive = true
}

variable "my_ip" {
  type        = string
  description = "IP publique autorisée pour SSH et l'API k3s, en /32"
}

variable "ssh_pubkey" {
  type = string
}

variable "server_type" {
  type    = string
  default = "cx33" # 4 vCPU / 8 Go : Langfuse ne tient pas sur 4 Go
}

variable "location" {
  type    = string
  default = "fsn1"
}
