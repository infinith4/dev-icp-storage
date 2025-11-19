'use client'

import { useEffect, useRef, useState } from 'react'
import { getStreamingUrl } from '@/utils/api'

interface VideoPlayerProps {
  fileId: number
}

export default function VideoPlayer({ fileId }: VideoPlayerProps) {
  const videoRef = useRef<HTMLVideoElement>(null)
  const [videoUrl, setVideoUrl] = useState<string | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    loadVideo()
  }, [fileId])

  const loadVideo = async () => {
    try {
      setLoading(true)
      setError(null)

      const url = getStreamingUrl(fileId)
      setVideoUrl(url)
    } catch (err) {
      console.error('Failed to load video:', err)
      setError('動画の読み込みに失敗しました')
    } finally {
      setLoading(false)
    }
  }

  if (loading) {
    return (
      <div className="aspect-video bg-gray-200 rounded-lg flex items-center justify-center">
        <div className="text-center">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto mb-4"></div>
          <p className="text-gray-600">動画を読み込み中...</p>
        </div>
      </div>
    )
  }

  if (error) {
    return (
      <div className="aspect-video bg-red-50 rounded-lg flex items-center justify-center">
        <div className="text-center p-4">
          <p className="text-red-600">{error}</p>
        </div>
      </div>
    )
  }

  return (
    <div className="space-y-4">
      <div className="aspect-video bg-black rounded-lg overflow-hidden">
        <video
          ref={videoRef}
          src={videoUrl || ''}
          controls
          className="w-full h-full"
          onError={(e) => {
            console.error('Video playback error:', e)
            setError('動画の再生に失敗しました')
          }}
        >
          お使いのブラウザは動画再生をサポートしていません。
        </video>
      </div>

      <div className="flex gap-2">
        <button
          onClick={() => videoRef.current?.play()}
          className="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
        >
          再生
        </button>
        <button
          onClick={() => videoRef.current?.pause()}
          className="px-4 py-2 bg-gray-600 text-white rounded-lg hover:bg-gray-700 transition-colors"
        >
          一時停止
        </button>
        <button
          onClick={() => {
            if (videoRef.current) {
              videoRef.current.currentTime = 0
              videoRef.current.pause()
            }
          }}
          className="px-4 py-2 bg-gray-600 text-white rounded-lg hover:bg-gray-700 transition-colors"
        >
          停止
        </button>
      </div>
    </div>
  )
}
